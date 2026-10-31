--- Markdown parser (CommonMark subset). No dependency on LÖVE.
---
--- Blocks: heading (#..######), paragraph, fenced code (``` / ~~~), block quote (>), bullet and
--- ordered lists (nested, with `[ ]`/`[x]` task items), horizontal rule, image-only paragraph.
--- GFM tables (with `:---:` alignment). Inline: **bold**, *italic*/_italic_, ~~strike~~,
--- `code`, [text](url), ![alt](url), <url> and bare http(s):// links, backslash escapes, hard breaks.
--- Unknown or unbalanced syntax stays as literal text.
---@class GUI.MdSpan
---@field text string
---@field bold boolean|nil
---@field italic boolean|nil
---@field strike boolean|nil
---@field code boolean|nil
---@field link string|nil       # target of a link
---@field image string|nil      # source of an inline image (the alt text is in `text`)
---@field brk boolean|nil        # hard line break (the span has no visible text)

---@class GUI.MdBlock
---@field type "heading"|"paragraph"|"code"|"quote"|"list"|"hr"|"image"|"table"
---@field level integer|nil     # heading: 1..6
---@field spans GUI.MdSpan[]|nil
---@field lang string|nil       # code: language of the fence
---@field text string|nil       # code: content
---@field blocks GUI.MdBlock[]|nil   # quote
---@field ordered boolean|nil   # list
---@field start integer|nil     # list: first number
---@field items { blocks: GUI.MdBlock[], task: "checked"|"unchecked"|nil }[]|nil
---@field src string|nil        # image
---@field alt string|nil
---@field header GUI.MdSpan[][]|nil   # table: spans of each header cell
---@field aligns ("left"|"center"|"right")[]|nil
---@field rows GUI.MdSpan[][][]|nil   # table: rows of cells

local Markdown = {}

---------------------------------------------------------------------------
-- Inline
---------------------------------------------------------------------------

local PUNCT = "[%p]"

local function copyStyle(s)
    return { bold = s.bold, italic = s.italic, strike = s.strike, link = s.link }
end

-- Index of the closing delimiter `delim` after `from`, or nil. Skips code spans and escapes; a
-- single-character delimiter ignores doubled ones (so `*a **b** c*` closes on the last `*`).
local function findClose(s, from, delim)
    local n, len = #s, #delim
    local i = from
    while i <= n do
        local c = s:sub(i, i)
        if c == "\\" then
            i = i + 2
        elseif c == "`" then
            local run = s:match("^`+", i)
            local close = s:find(run, i + #run, true)
            i = close and close + #run or i + #run
        elseif s:sub(i, i + len - 1) == delim then
            if len == 1 and s:sub(i + 1, i + 1) == delim then
                i = i + 2
            elseif i > from then
                return i
            else
                i = i + len
            end
        else
            i = i + 1
        end
    end
end

-- Index of the `]` that closes the `[` at `open` (nesting-aware), or nil.
local function matchBracket(s, open)
    local depth, i = 0, open
    while i <= #s do
        local c = s:sub(i, i)
        if c == "\\" then i = i + 1
        elseif c == "[" then depth = depth + 1
        elseif c == "]" then
            depth = depth - 1
            if depth == 0 then return i end
        end
        i = i + 1
    end
end

local function push(out, text, style, extra)
    if text == "" then return end
    local last = out[#out]
    if not extra and last and not last.code and not last.image and not last.brk and last.bold == style.bold
        and last.italic == style.italic and last.strike == style.strike and last.link == style.link then
        last.text = last.text .. text
        return
    end
    local span = { text = text, bold = style.bold, italic = style.italic, strike = style.strike, link = style.link }
    if extra then for k, v in pairs(extra) do span[k] = v end end
    out[#out + 1] = span
end

local function parseInline(s, style, out)
    local i, n = 1, #s
    while i <= n do
        local nxt = s:find("[\\`%*_~%[!<hH\1]", i)
        if not nxt then push(out, s:sub(i), style); break end
        if nxt > i then push(out, s:sub(i, nxt - 1), style) end
        i = nxt
        local c = s:sub(i, i)
        local handled = false

        if c == "\\" and s:sub(i + 1, i + 1):match(PUNCT) then
            push(out, s:sub(i + 1, i + 1), style); i = i + 2; handled = true
        elseif c == "\1" then
            push(out, "\n", style, { brk = true }); i = i + 1; handled = true -- hard break marker (see Markdown.parseInline)
        elseif c == "`" then
            local run = s:match("^`+", i)
            local close = s:find(run, i + #run, true)
            if close then
                local code = s:sub(i + #run, close - 1):gsub("\n", " ")
                if code:match("^ .* $") and code:match("%S") then code = code:sub(2, -2) end
                push(out, code, style, { code = true })
                i = close + #run; handled = true
            end
        elseif c == "*" or c == "_" or c == "~" then
            local run = #s:match("^%" .. c .. "+", i)
            local len = c == "~" and (run >= 2 and 2 or 0) or math.min(run, 3)
            local delim = c:rep(len)
            if len == 0 then
                -- a lone `~` is literal
            else
                local prev, after = s:sub(i - 1, i - 1), s:sub(i + #delim, i + #delim)
                -- `_` inside words (snake_case) is not emphasis; an opener must be followed by a non-space
                local okOpen = after ~= "" and not after:match("%s")
                if c == "_" and prev:match("[%w]") then okOpen = false end
                local close = okOpen and findClose(s, i + #delim, delim)
                if close and c == "_" and s:sub(close + #delim, close + #delim):match("[%w]") then close = nil end
                if close and not s:sub(close - 1, close - 1):match("%s") then
                    local inner = copyStyle(style)
                    if c == "~" then inner.strike = true
                    else
                        inner.bold = len >= 2 or style.bold
                        inner.italic = len ~= 2 or style.italic
                    end
                    parseInline(s:sub(i + #delim, close - 1), inner, out)
                    i = close + #delim; handled = true
                end
            end
        elseif c == "[" or (c == "!" and s:sub(i + 1, i + 1) == "[") then
            local isImage = c == "!"
            local open = isImage and i + 1 or i
            local close = matchBracket(s, open)
            if close and s:sub(close + 1, close + 1) == "(" then
                local rp = s:find(")", close + 2, true)
                if rp then
                    local label = s:sub(open + 1, close - 1)
                    local url = s:sub(close + 2, rp - 1):match("^%s*(%S+)")
                    if url then
                        if isImage then
                            push(out, label, style, { image = url })
                        else
                            local inner = copyStyle(style)
                            inner.link = url
                            parseInline(label, inner, out)
                        end
                        i = rp + 1; handled = true
                    end
                end
            end
        elseif c == "<" then
            local url = s:match("^<(https?://[^%s>]+)>", i)
            if url then
                local inner = copyStyle(style); inner.link = url
                push(out, url, inner)
                i = i + #url + 2; handled = true
            end
        elseif c == "h" or c == "H" then
            local url = s:match("^[hH][tT][tT][pP][sS]?://[^%s<>]+", i)
            local prev = s:sub(i - 1, i - 1)
            if url and not prev:match("[%w]") then
                url = url:gsub("[%.,;:!%?%)]+$", "")
                local inner = copyStyle(style); inner.link = url
                push(out, url, inner)
                i = i + #url; handled = true
            end
        end

        if not handled then push(out, c, style); i = i + 1 end
    end
    return out
end

--- Inline Markdown -> list of spans. Soft line breaks become spaces; hard breaks (two trailing
--- spaces or a backslash) become a `"\n"` span.
---@param s string
---@return GUI.MdSpan[]
function Markdown.parseInline(s)
    -- hard breaks become the control marker "\1" before the soft ones are flattened to spaces
    s = s:gsub("\\\n", "\1"):gsub("  +\n", "\1"):gsub("[ \t]*\n[ \t]*", " ")
    return parseInline(s, {}, {})
end

---------------------------------------------------------------------------
-- Blocks
---------------------------------------------------------------------------

local function isBlank(l) return not l:find("%S") end
local function indentOf(l) return #l:match("^[ \t]*") end

local function isFence(l)
    local fence, info = l:match("^%s?%s?%s?(```+)%s*(.-)%s*$")
    if not fence then fence, info = l:match("^%s?%s?%s?(~~~+)%s*(.-)%s*$") end
    return fence, info
end

local function isHr(l)
    local t = l:gsub("%s", "")
    return #t >= 3 and (t:match("^%-+$") or t:match("^%*+$") or t:match("^_+$")) and true or false
end

local function listMarker(l)
    local ind, mark, rest = l:match("^( *)([%-%*%+])%s+(.*)$")
    if mark then return #ind, mark, false, rest end
    local ind2, num, delim, rest2 = l:match("^( *)(%d+)([%.%)])%s+(.*)$")
    if num then return #ind2, tonumber(num), true, rest2, #num + 1 end
end

local function startsBlock(l)
    return l:match("^ ? ? ?#+%s") or isFence(l) or l:match("^ ? ? ?>") or isHr(l) or listMarker(l) ~= nil
end

local function isTableSep(l)
    return l and l:find("|", 1, true) and l:match("^%s*|?%s*:?%-+:?%s*|[%s|:%-]*$") ~= nil
end

-- Splits a table row into trimmed cell strings (`\|` is a literal pipe, outer pipes are optional).
local function splitCells(l)
    l = l:match("^%s*(.-)%s*$")
    if l:sub(1, 1) == "|" then l = l:sub(2) end
    if l:sub(-1) == "|" and l:sub(-2, -2) ~= "\\" then l = l:sub(1, -2) end
    local cells, buf = {}, {}
    local i = 1
    while i <= #l do
        local c = l:sub(i, i)
        if c == "\\" and l:sub(i + 1, i + 1) == "|" then
            buf[#buf + 1] = "|"; i = i + 2
        elseif c == "|" then
            cells[#cells + 1] = table.concat(buf):match("^%s*(.-)%s*$"); buf = {}; i = i + 1
        else
            buf[#buf + 1] = c; i = i + 1
        end
    end
    cells[#cells + 1] = table.concat(buf):match("^%s*(.-)%s*$")
    return cells
end

local parseBlocks

local function parseList(lines, i, n)
    local indent, mark, ordered, rest, numw = listMarker(lines[i])
    local list = { type = "list", ordered = ordered, start = ordered and mark or nil, items = {} }
    local sameKind = function(l)
        local ind, m, ord = listMarker(l)
        return ind and ind == indent and ord == ordered and (ordered or m == mark)
    end
    while i <= n and lines[i] and sameKind(lines[i]) do
        local _, _, _, first, nw = listMarker(lines[i])
        local contentIndent = indent + (nw or 1) + 1
        local itemLines = { first }
        i = i + 1
        while i <= n do
            local l = lines[i]
            if isBlank(l) then
                -- blank line: the item goes on only if an indented line follows
                local j = i
                while j <= n and isBlank(lines[j]) do j = j + 1 end
                if j <= n and indentOf(lines[j]) >= contentIndent then
                    for _ = i, j - 1 do itemLines[#itemLines + 1] = "" end
                    i = j
                else break end
            elseif indentOf(l) >= contentIndent then
                itemLines[#itemLines + 1] = l:sub(contentIndent + 1)
                i = i + 1
            elseif not startsBlock(l) and not isBlank(lines[i - 1]) then
                itemLines[#itemLines + 1] = l -- lazy continuation of the paragraph
                i = i + 1
            else break end
        end
        local item = { }
        local mark2, text = itemLines[1]:match("^%[([ xX])%]%s+(.*)$")
        if mark2 then
            item.task = mark2 == " " and "unchecked" or "checked"
            itemLines[1] = text
        end
        item.blocks = parseBlocks(itemLines)
        list.items[#list.items + 1] = item
        -- blank lines between items of the same list
        local j = i
        while j <= n and isBlank(lines[j]) do j = j + 1 end
        if j > i and j <= n and sameKind(lines[j]) then i = j end
    end
    return list, i
end

parseBlocks = function(lines)
    local blocks, i, n = {}, 1, #lines
    while i <= n do
        local l = lines[i]
        local fence, info = isFence(l)
        local hashes, title = l:match("^ ? ? ?(#+)%s+(.-)%s*$")
        if isBlank(l) then
            i = i + 1
        elseif fence then
            local code, ch = {}, fence:sub(1, 1)
            i = i + 1
            while i <= n and not (lines[i]:match("^%s?%s?%s?" .. ch:rep(#fence) .. ch .. "*%s*$")) do
                code[#code + 1] = lines[i]; i = i + 1
            end
            i = i + 1
            blocks[#blocks + 1] = { type = "code", lang = info ~= "" and info:match("^%S+") or nil, text = table.concat(code, "\n") }
        elseif hashes and #hashes <= 6 then
            title = title:gsub("%s+#+$", "")
            blocks[#blocks + 1] = { type = "heading", level = #hashes, spans = Markdown.parseInline(title) }
            i = i + 1
        elseif isHr(l) then
            blocks[#blocks + 1] = { type = "hr" }
            i = i + 1
        elseif l:match("^ ? ? ?>") then
            local inner = {}
            while i <= n and lines[i]:match("^ ? ? ?>") do
                inner[#inner + 1] = lines[i]:gsub("^ ? ? ?> ?", "", 1); i = i + 1
            end
            blocks[#blocks + 1] = { type = "quote", blocks = parseBlocks(inner) }
        elseif listMarker(l) then
            local list
            list, i = parseList(lines, i, n)
            blocks[#blocks + 1] = list
        elseif l:find("|", 1, true) and isTableSep(lines[i + 1]) then
            local head, seps = splitCells(l), splitCells(lines[i + 1])
            if #head == #seps then
                local aligns = {}
                for c, sep in ipairs(seps) do
                    local left, right = sep:sub(1, 1) == ":", sep:sub(-1) == ":"
                    aligns[c] = (left and right) and "center" or right and "right" or left and "left" or nil
                end
                local ncols = #head
                local header = {}
                for c = 1, ncols do header[c] = Markdown.parseInline(head[c]) end
                local rows = {}
                i = i + 2
                while i <= n and not isBlank(lines[i]) and not startsBlock(lines[i]) do
                    local cells, row = splitCells(lines[i]), {}
                    for c = 1, ncols do row[c] = Markdown.parseInline(cells[c] or "") end -- missing cells are empty
                    rows[#rows + 1] = row
                    i = i + 1
                end
                blocks[#blocks + 1] = { type = "table", header = header, aligns = aligns, rows = rows }
            else
                -- the delimiter row does not match the header: plain paragraph
                blocks[#blocks + 1] = { type = "paragraph", spans = Markdown.parseInline(l) }
                i = i + 1
            end
        else
            local para = { l }
            i = i + 1
            while i <= n and not isBlank(lines[i]) and not startsBlock(lines[i]) do
                para[#para + 1] = lines[i]; i = i + 1
            end
            local spans = Markdown.parseInline(table.concat(para, "\n"))
            if #spans == 1 and spans[1].image then
                blocks[#blocks + 1] = { type = "image", src = spans[1].image, alt = spans[1].text }
            else
                blocks[#blocks + 1] = { type = "paragraph", spans = spans }
            end
        end
    end
    return blocks
end

--- Parses a Markdown document into blocks.
---@param src string
---@return GUI.MdBlock[]
function Markdown.parse(src)
    src = src:gsub("\r\n?", "\n"):gsub("\t", "    ")
    local lines = {}
    for line in (src .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
    return parseBlocks(lines)
end

return Markdown
