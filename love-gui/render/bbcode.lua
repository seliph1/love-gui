--- BBCode parser and AST builder. No dependency on LÖVE.
---
--- Supports inline tags ([b], [i], [u], [s]/[strike], [color=...], [bg=...], [size=...],
--- [font=...], [url=...], [code], [img], [icon], [br]) and block tags ([quote], [quote=...],
--- [align=...], [center], [right], [left], [h1]..[h6], [list], [hr]).
--- Unclosed tags are automatically closed, unknown tags stay as literal text, and brackets
--- can be escaped with [[ or \[, \].

---@class GUI.RichSpan
---@field text string
---@field bold? boolean
---@field italic? boolean
---@field underline? boolean
---@field strike? boolean
---@field color? GUI.Color
---@field bg? GUI.Color
---@field size? number|string
---@field font? string
---@field link? string
---@field code? boolean
---@field image? string
---@field imageW? number
---@field imageH? number
---@field icon? string
---@field brk? boolean

---@class GUI.RichBlock
---@field type "paragraph"|"heading"|"quote"|"list"|"code"|"hr"
---@field level? integer             # heading: 1..6
---@field align? "left"|"center"|"right"|"justify"
---@field spans? GUI.RichSpan[]
---@field author? string             # quote author
---@field blocks? GUI.RichBlock[]    # nested blocks for quote
---@field ordered? boolean           # list
---@field start? integer             # list: first number
---@field items? { blocks: GUI.RichBlock[] }[]
---@field text? string               # code block text
---@field lang? string               # code block language

local BBCode = {}

local NAMED_COLORS = {
    white       = { 1, 1, 1, 1 },
    black       = { 0, 0, 0, 1 },
    red         = { 1, 0.27, 0.27, 1 },
    green       = { 0.3, 0.85, 0.3, 1 },
    blue        = { 0.35, 0.55, 1, 1 },
    yellow      = { 1, 0.9, 0.3, 1 },
    orange      = { 1, 0.6, 0.2, 1 },
    cyan        = { 0.3, 0.9, 0.9, 1 },
    magenta     = { 0.9, 0.35, 0.9, 1 },
    purple      = { 0.6, 0.4, 0.9, 1 },
    pink        = { 1, 0.6, 0.8, 1 },
    gray        = { 0.6, 0.6, 0.6, 1 },
    grey        = { 0.6, 0.6, 0.6, 1 },
    darkgray    = { 0.3, 0.3, 0.3, 1 },
    darkgrey    = { 0.3, 0.3, 0.3, 1 },
    lightgray   = { 0.82, 0.82, 0.82, 1 },
    lightgrey   = { 0.82, 0.82, 0.82, 1 },
    lime        = { 0.2, 0.95, 0.2, 1 },
    gold        = { 1, 0.84, 0, 1 },
    silver      = { 0.75, 0.75, 0.75, 1 },
    navy        = { 0, 0, 0.5, 1 },
    teal        = { 0, 0.5, 0.5, 1 },
    maroon      = { 0.5, 0, 0, 1 },
    olive       = { 0.5, 0.5, 0, 1 },
}

--- "#rgb" | "#rrggbb" | "#rrggbbaa" | "red" | "rgb(r,g,b)" -> { r, g, b, a } or nil.
---@param s string
---@return GUI.Color|nil
function BBCode.parseColor(s)
    if type(s) ~= "string" then return nil end
    s = s:lower():match("^%s*(.-)%s*$")
    if not s or s == "" then return nil end
    local named = NAMED_COLORS[s]
    if named then return { named[1], named[2], named[3], named[4] or 1 } end

    -- rgb(r, g, b) or rgba(r, g, b, a)
    local r, g, b, a = s:match("^rgba?%s*%(%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*(.-)%)$")
    if r and g and b then
        local alpha = 1
        if a and a ~= "" then
            local av = a:match(",%s*([%d%.]+)")
            if av then alpha = tonumber(av) or 1 end
        end
        return { tonumber(r) / 255, tonumber(g) / 255, tonumber(b) / 255, alpha }
    end

    local hex = s:match("^#?(%x+)$")
    if not hex then return nil end
    if #hex == 3 then hex = hex:gsub(".", "%0%0") end
    if #hex == 4 then
        local r, g, b, a = hex:sub(1, 1), hex:sub(2, 2), hex:sub(3, 3), hex:sub(4, 4)
        hex = r .. r .. g .. g .. b .. b .. a .. a
    end
    if #hex == 6 then hex = hex .. "ff" end
    if #hex ~= 8 then return nil end
    local c = {}
    for i = 1, 4 do c[i] = tonumber(hex:sub(i * 2 - 1, i * 2), 16) / 255 end
    return c
end

--- Strips all BBCode tags, returning only plain visible text.
---@param str string
---@return string
function BBCode.strip(str)
    if type(str) ~= "string" then return tostring(str or "") end
    local s = str:gsub("%[%[", "\1"):gsub("%]%]", "\2")
    s = s:gsub("%[/?%w+[^%]]*%]", "")
    s = s:gsub("%[%*]", "")
    s = s:gsub("\1", "["):gsub("\2", "]")
    return s
end

-- Helper to clone an inline style table
local function cloneStyle(st)
    return {
        bold = st.bold,
        italic = st.italic,
        underline = st.underline,
        strike = st.strike,
        color = st.color,
        bg = st.bg,
        size = st.size,
        font = st.font,
        link = st.link,
        code = st.code,
    }
end

-- Helper to push a text span merging with the previous span if styles match
local function pushSpan(spans, text, style, extra)
    if not text or text == "" then return end
    text = text:gsub("\1", "["):gsub("\2", "]")
    if text == "" then return end
    local last = spans[#spans]
    if not extra and last and not last.code and not last.image and not last.icon and not last.brk
        and last.bold == style.bold
        and last.italic == style.italic
        and last.underline == style.underline
        and last.strike == style.strike
        and last.color == style.color
        and last.bg == style.bg
        and last.size == style.size
        and last.font == style.font
        and last.link == style.link then
        last.text = last.text .. text
        return
    end
    local span = {
        text = text,
        bold = style.bold,
        italic = style.italic,
        underline = style.underline,
        strike = style.strike,
        color = style.color,
        bg = style.bg,
        size = style.size,
        font = style.font,
        link = style.link,
        code = style.code,
    }
    if extra then
        for k, v in pairs(extra) do span[k] = v end
    end
    spans[#spans + 1] = span
end

-- Parses tag name and attribute: e.g. "color=#f00" -> "color", "#f00"
-- or "img width=32 height=32" -> "img", { width = 32, height = 32 }
local function parseTag(raw)
    local isClose = raw:sub(1, 1) == "/"
    if isClose then
        local name = raw:sub(2):match("^%s*(%w+)%s*$")
        return true, name and name:lower() or "", nil
    end
    local name, val = raw:match("^%s*(%w+)%s*=%s*(.-)%s*$")
    if name then
        -- clean quotes around value
        val = val:match('^"(.-)"$') or val:match("^'(.-)'$") or val
        return false, name:lower(), val
    end
    name, val = raw:match("^%s*(%w+)%s+(.-)%s*$")
    if name and val then
        local attrs = {}
        for k, v in val:gmatch('(%w+)%s*=%s*["\']?([^"\'%s]+)["\']?') do
            attrs[k:lower()] = v
        end
        return false, name:lower(), attrs
    end
    name = raw:match("^%s*(%w+)%s*$")
    return false, name and name:lower() or "", nil
end

local function isListTag(name)
    name = name and name:lower()
    return name == "list" or name == "ul" or name == "ol"
end

-- Finds matching close tag position, respecting nested tags and skipping [code] blocks.
local function findMatchingClose(str, from, tag)
    local n = #str
    local depth = 1
    local i = from
    local matchAnyList = isListTag(tag)

    while i <= n do
        local tagStart = str:find("%[", i)
        if not tagStart then break end

        local after = str:sub(tagStart + 1)
        local codeName = after:match("^(code)[%s%]]") or after:match("^(pre)[%s%]]")
        if codeName then
            local cEnd = str:find("%[/" .. codeName .. "%]", tagStart + #codeName + 1)
            i = cEnd and (cEnd + #codeName + 3) or (n + 1)
        else
            local isClose = str:sub(tagStart + 1, tagStart + 1) == "/"
            if isClose then
                local closeName = str:sub(tagStart + 2):match("^(%w+)")
                local matches = closeName and ((matchAnyList and isListTag(closeName)) or (closeName:lower() == tag:lower()))
                if matches then
                    depth = depth - 1
                    if depth == 0 then
                        return tagStart
                    end
                    i = tagStart + #closeName + 3
                else
                    i = tagStart + 2
                end
            else
                local openName = str:sub(tagStart + 1):match("^(%w+)")
                local matches = openName and ((matchAnyList and isListTag(openName)) or (openName:lower() == tag:lower()))
                if matches then
                    depth = depth + 1
                    i = tagStart + #openName + 1
                else
                    i = tagStart + 1
                end
            end
        end
    end
    return nil
end

local function splitListItems(listBody)
    local items = {}
    local itemStarts = {}
    local i, n = 1, #listBody

    while i <= n do
        local tagStart = listBody:find("%[", i)
        if not tagStart then break end

        local after = listBody:sub(tagStart + 1)
        local codeName = after:match("^(code)[%s%]]") or after:match("^(pre)[%s%]]")
        if codeName then
            local cEnd = listBody:find("%[/" .. codeName .. "%]", tagStart + #codeName + 1)
            i = cEnd and (cEnd + #codeName + 3) or (n + 1)
        elseif isListTag(after:match("^(%w+)")) then
            local lName = after:match("^(%w+)")
            local closePos = findMatchingClose(listBody, tagStart + #lName + 1, lName)
            local closeRb = closePos and listBody:find("]", closePos)
            i = closeRb and (closeRb + 1) or (n + 1)
        elseif listBody:sub(tagStart, tagStart + 2) == "[*]" then
            itemStarts[#itemStarts + 1] = tagStart + 3
            i = tagStart + 3
        else
            i = tagStart + 1
        end
    end

    if #itemStarts > 0 then
        for idx = 1, #itemStarts do
            local s = itemStarts[idx]
            local nextTag = itemStarts[idx + 1]
            local e = nextTag and (nextTag - 4) or n
            local raw = listBody:sub(s, e)
            local clean = raw:match("^%s*(.-)%s*$")
            if clean and clean ~= "" then
                items[#items + 1] = clean
            end
        end
    else
        for line in listBody:gmatch("[^\n]+") do
            local clean = line:match("^%s*(.-)%s*$")
            if clean and clean ~= "" then
                items[#items + 1] = clean
            end
        end
    end

    return items
end

--- Parses BBCode text into structured blocks and spans.
---@param str string
---@return GUI.RichBlock[]
function BBCode.parse(str)
    if type(str) ~= "string" then str = tostring(str or "") end
    -- Normalize line endings
    str = str:gsub("\r\n", "\n"):gsub("\r", "\n")

    local blocks = {}
    local currentSpans = {}
    local currentAlign = "left"

    local function isOnlyWhitespace(spans)
        for _, s in ipairs(spans) do
            if s.image or s.icon then return false end
            if s.text and s.text:match("%S") then return false end
        end
        return true
    end

    local function flushParagraph()
        if #currentSpans > 0 and not isOnlyWhitespace(currentSpans) then
            blocks[#blocks + 1] = {
                type = "paragraph",
                align = currentAlign,
                spans = currentSpans,
            }
        end
        currentSpans = {}
    end

    local i, n = 1, #str
    local styleStack = { { align = "left" } }
    local currentStyle = styleStack[1]

    while i <= n do
        local lb = str:find("[", i, true)
        if not lb then
            local tail = str:sub(i)
            if tail ~= "" then
                pushSpan(currentSpans, tail, currentStyle)
            end
            break
        end

        if lb > i then
            pushSpan(currentSpans, str:sub(i, lb - 1), currentStyle)
        end

        -- Check escaped bracket: [[ -> [
        if str:sub(lb, lb + 1) == "[[" then
            pushSpan(currentSpans, "[", currentStyle)
            i = lb + 2
        else
            local rb = str:find("]", lb + 1, true)
            if not rb then
                -- No closing bracket, treat rest as plain text
                pushSpan(currentSpans, str:sub(lb), currentStyle)
                break
            end

            local tagContent = str:sub(lb + 1, rb - 1)
            local isClose, tagName, tagVal = parseTag(tagContent)

            if not tagName or tagName == "" then
                pushSpan(currentSpans, "[", currentStyle)
                i = lb + 1
            elseif tagName == "br" then
                pushSpan(currentSpans, "\n", currentStyle, { brk = true })
                i = rb + 1
            elseif tagName == "hr" then
                flushParagraph()
                blocks[#blocks + 1] = { type = "hr" }
                i = rb + 1
            elseif not isClose and (tagName == "code" or tagName == "pre") then
                -- Check if it is a block code or inline code
                local closePattern = "%[/" .. tagName .. "%]"
                local codeEnd = str:find(closePattern, rb + 1)
                local codeContent
                if codeEnd then
                    codeContent = str:sub(rb + 1, codeEnd - 1)
                    i = codeEnd + #tagName + 3
                else
                    codeContent = str:sub(rb + 1)
                    i = n + 1
                end
                if codeContent:find("\n") then
                    flushParagraph()
                    -- remove single leading/trailing newline if present
                    if codeContent:sub(1, 1) == "\n" then codeContent = codeContent:sub(2) end
                    if codeContent:sub(-1) == "\n" then codeContent = codeContent:sub(1, -2) end
                    local lang = type(tagVal) == "string" and tagVal ~= "" and tagVal or nil
                    blocks[#blocks + 1] = {
                        type = "code",
                        text = codeContent,
                        lang = lang,
                    }
                else
                    pushSpan(currentSpans, codeContent, currentStyle, { code = true })
                end
            elseif not isClose and tagName == "img" then
                local imgEnd = str:find("%[/img%]", rb + 1)
                local src, w, h
                if imgEnd then
                    src = str:sub(rb + 1, imgEnd - 1):match("^%s*(.-)%s*$")
                    i = imgEnd + 6
                else
                    src = type(tagVal) == "string" and tagVal or ""
                    i = rb + 1
                end
                if type(tagVal) == "table" then
                    w = tonumber(tagVal.width or tagVal.w)
                    h = tonumber(tagVal.height or tagVal.h)
                elseif type(tagVal) == "string" and tagVal:find(",") then
                    local sw, sh = tagVal:match("^(%d+)%s*,%s*(%d+)$")
                    w, h = tonumber(sw), tonumber(sh)
                end
                if src ~= "" then
                    pushSpan(currentSpans, "[" .. src .. "]", currentStyle, {
                        image = src,
                        imageW = w,
                        imageH = h,
                    })
                end
            elseif not isClose and tagName == "icon" then
                local iconName, iconSize
                if type(tagVal) == "table" then
                    iconName = tagVal.name or tagVal.icon
                    iconSize = tonumber(tagVal.size or tagVal.s)
                elseif type(tagVal) == "string" and tagVal ~= "" then
                    local name, sz = tagVal:match("^([^%s=]+)%s+size=(%d+)$")
                    if name then
                        iconName, iconSize = name, tonumber(sz)
                    else
                        iconName = tagVal
                    end
                end

                if not iconName or iconName == "" then
                    local iconEnd = str:find("%[/icon%]", rb + 1)
                    if iconEnd then
                        iconName = str:sub(rb + 1, iconEnd - 1):match("^%s*(.-)%s*$")
                        i = iconEnd + 7
                    else
                        i = rb + 1
                    end
                else
                    i = rb + 1
                end

                if iconName and iconName ~= "" then
                    pushSpan(currentSpans, " ", currentStyle, {
                        icon = iconName,
                        iconSize = iconSize,
                    })
                end
            elseif not isClose and tagName == "quote" then
                flushParagraph()
                local qEnd = findMatchingClose(str, rb + 1, "quote")
                local quoteBody
                if qEnd then
                    quoteBody = str:sub(rb + 1, qEnd - 1)
                    local closeRb = str:find("]", qEnd)
                    i = closeRb and (closeRb + 1) or (qEnd + 8)
                else
                    quoteBody = str:sub(rb + 1)
                    i = n + 1
                end
                local innerBlocks = BBCode.parse(quoteBody)
                blocks[#blocks + 1] = {
                    type = "quote",
                    author = type(tagVal) == "string" and tagVal ~= "" and tagVal or nil,
                    blocks = innerBlocks,
                }
            elseif not isClose and (tagName == "list" or tagName == "ul" or tagName == "ol") then
                flushParagraph()
                local listEnd = findMatchingClose(str, rb + 1, tagName)
                local listBody
                if listEnd then
                    listBody = str:sub(rb + 1, listEnd - 1)
                    local closeRb = str:find("]", listEnd)
                    i = closeRb and (closeRb + 1) or (listEnd + #tagName + 3)
                else
                    listBody = str:sub(rb + 1)
                    i = n + 1
                end
                local isOrdered = tagName == "ol" or (type(tagVal) == "string" and (tagVal == "1" or tagVal == "a" or tagVal == "decimal"))
                local rawItems = splitListItems(listBody)
                local items = {}
                for _, rawItem in ipairs(rawItems) do
                    items[#items + 1] = { blocks = BBCode.parse(rawItem) }
                end
                blocks[#blocks + 1] = {
                    type = "list",
                    ordered = isOrdered,
                    start = 1,
                    items = items,
                }
            elseif not isClose and tagName:match("^h[1-6]$") then
                flushParagraph()
                local level = tonumber(tagName:sub(2, 2))
                local closeTag = "%[/" .. tagName .. "%]"
                local hEnd = str:find(closeTag, rb + 1)
                local hBody
                if hEnd then
                    hBody = str:sub(rb + 1, hEnd - 1)
                    i = hEnd + 5
                else
                    hBody = str:sub(rb + 1)
                    i = n + 1
                end
                local hParsed = BBCode.parse(hBody)
                local hSpans = {}
                for _, b in ipairs(hParsed) do
                    if b.spans then
                        for _, s in ipairs(b.spans) do hSpans[#hSpans + 1] = s end
                    end
                end
                blocks[#blocks + 1] = {
                    type = "heading",
                    level = level,
                    spans = hSpans,
                }
            elseif not isClose and (tagName == "align" or tagName == "center" or tagName == "right" or tagName == "left" or tagName == "justify") then
                flushParagraph()
                local alignVal = tagName == "align" and (type(tagVal) == "string" and tagVal:lower() or "left") or tagName
                if alignVal ~= "left" and alignVal ~= "center" and alignVal ~= "right" and alignVal ~= "justify" then
                    alignVal = "left"
                end
                currentAlign = alignVal
                local newStyle = cloneStyle(currentStyle)
                newStyle._tag = tagName
                newStyle.align = alignVal
                styleStack[#styleStack + 1] = newStyle
                currentStyle = newStyle
                i = rb + 1
            elseif isClose and (tagName == "align" or tagName == "center" or tagName == "right" or tagName == "left" or tagName == "justify") then
                flushParagraph()
                for sIdx = #styleStack, 2, -1 do
                    if styleStack[sIdx]._tag == tagName or (tagName == "align" and styleStack[sIdx]._tag == "align") then
                        table.remove(styleStack, sIdx)
                        break
                    end
                end
                currentStyle = styleStack[#styleStack]
                currentAlign = currentStyle.align or "left"
                i = rb + 1
            elseif not isClose and (tagName == "b" or tagName == "strong") then
                local s = cloneStyle(currentStyle)
                s.bold = true
                s._tag = tagName
                styleStack[#styleStack + 1] = s
                currentStyle = s
                i = rb + 1
            elseif not isClose and (tagName == "i" or tagName == "em") then
                local s = cloneStyle(currentStyle)
                s.italic = true
                s._tag = tagName
                styleStack[#styleStack + 1] = s
                currentStyle = s
                i = rb + 1
            elseif not isClose and (tagName == "u" or tagName == "ins") then
                local s = cloneStyle(currentStyle)
                s.underline = true
                s._tag = tagName
                styleStack[#styleStack + 1] = s
                currentStyle = s
                i = rb + 1
            elseif not isClose and (tagName == "s" or tagName == "strike" or tagName == "del") then
                local s = cloneStyle(currentStyle)
                s.strike = true
                s._tag = tagName
                styleStack[#styleStack + 1] = s
                currentStyle = s
                i = rb + 1
            elseif not isClose and tagName == "color" then
                local colorVal = BBCode.parseColor(type(tagVal) == "string" and tagVal or "")
                local s = cloneStyle(currentStyle)
                s.color = colorVal or s.color
                s._tag = "color"
                styleStack[#styleStack + 1] = s
                currentStyle = s
                i = rb + 1
            elseif not isClose and tagName == "bg" then
                local bgVal = BBCode.parseColor(type(tagVal) == "string" and tagVal or "")
                local s = cloneStyle(currentStyle)
                s.bg = bgVal or s.bg
                s._tag = "bg"
                styleStack[#styleStack + 1] = s
                currentStyle = s
                i = rb + 1
            elseif not isClose and tagName == "size" then
                local sz = type(tagVal) == "string" and tonumber(tagVal:match("([%d%.]+)")) or nil
                local s = cloneStyle(currentStyle)
                if sz then s.size = sz end
                s._tag = "size"
                styleStack[#styleStack + 1] = s
                currentStyle = s
                i = rb + 1
            elseif not isClose and tagName == "font" then
                local s = cloneStyle(currentStyle)
                s.font = type(tagVal) == "string" and tagVal or nil
                s._tag = "font"
                styleStack[#styleStack + 1] = s
                currentStyle = s
                i = rb + 1
            elseif not isClose and tagName == "url" then
                local target
                if type(tagVal) == "string" and tagVal ~= "" then
                    target = tagVal
                    i = rb + 1
                else
                    local closeUrl = str:find("%[/url%]", rb + 1)
                    if closeUrl then
                        target = str:sub(rb + 1, closeUrl - 1)
                    else
                        target = ""
                    end
                    i = rb + 1
                end
                local s = cloneStyle(currentStyle)
                s.link = target
                s._tag = "url"
                styleStack[#styleStack + 1] = s
                currentStyle = s
            elseif isClose then
                -- Pop style matching tagName
                local normClose = tagName
                if normClose == "strong" then normClose = "b"
                elseif normClose == "em" then normClose = "i"
                elseif normClose == "ins" then normClose = "u"
                elseif normClose == "del" or normClose == "strike" then normClose = "s" end

                local foundIdx
                for sIdx = #styleStack, 2, -1 do
                    local t = styleStack[sIdx]._tag
                    if t == normClose or t == tagName then
                        foundIdx = sIdx
                        break
                    end
                end
                if foundIdx then
                    table.remove(styleStack, foundIdx)
                    currentStyle = styleStack[#styleStack]
                end
                i = rb + 1
            else
                -- Unknown tag, emit as literal text
                pushSpan(currentSpans, str:sub(lb, rb), currentStyle)
                i = rb + 1
            end
        end
    end

    flushParagraph()
    return blocks
end

--- Converts BBCode to LÖVE's colored table format: { color1, "text1", color2, "text2", ... }.
--- Ideal for direct use with `love.graphics.print(table, x, y)`.
---@param str string
---@param defaultColor? GUI.Color
---@return table
function BBCode.toColored(str, defaultColor)
    defaultColor = defaultColor or { 1, 1, 1, 1 }
    local blocks = BBCode.parse(str)
    local out = {}
    for bi, b in ipairs(blocks) do
        if b.spans then
            for _, s in ipairs(b.spans) do
                out[#out + 1] = s.color or defaultColor
                out[#out + 1] = s.text
            end
        elseif b.text then
            out[#out + 1] = defaultColor
            out[#out + 1] = b.text
        end
        if bi < #blocks then
            out[#out + 1] = defaultColor
            out[#out + 1] = "\n"
        end
    end
    if #out == 0 then
        out[1] = defaultColor
        out[2] = ""
    end
    return out
end

return BBCode