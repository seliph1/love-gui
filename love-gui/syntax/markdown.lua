-- Markdown lexer (CommonMark + GFM tables), line by line. State between lines: nil, or an open
-- fenced code block: "<fence char><fence length>|<language>|<state of the language's lexer>".
-- Fenced code is highlighted with the lexer of its language when there is one.
--
-- Kinds: heading text `keyword` (its `#` is `punct`), **bold** `builtin`, *italic* `constant`,
-- ~~strike~~ and horizontal rules `comment`, `code` `string`, link text `function` and its URL `meta`,
-- list/quote markers and task boxes `operator`, table pipes and fences `punct`, \escapes `escape`,
-- HTML tags `tag`. Inline spans do not nest and do not cross lines.
local Syntax = require((...):match("^(.*)%.[^.]+$"))
local push = Syntax.push

local M = { name = "markdown", comment = nil }

local function encode(sub)
    if sub == nil then return "" end
    return (type(sub) == "number" and "n" or "s") .. tostring(sub)
end

local function decode(s)
    if s == "" then return nil end
    local v = s:sub(2)
    return s:sub(1, 1) == "n" and tonumber(v) or v
end

-- Pushes [s, e] unless it is empty.
local function span(toks, s, e, kind)
    if e >= s then push(toks, s, e, kind) end
end

-- Closing delimiter after `from` (same rules as render/markdown.lua), or nil.
local function findClose(line, from, to, delim)
    local len, j = #delim, from
    while j <= to do
        local c = line:sub(j, j)
        if c == "\\" then
            j = j + 2
        elseif c == "`" then
            local run = line:match("^`+", j)
            local close = line:find(run, j + #run, true)
            j = close and close + #run or j + #run
        elseif line:sub(j, j + len - 1) == delim then
            if len == 1 and line:sub(j + 1, j + 1) == delim then j = j + 2
            elseif j > from then return j
            else j = j + len end
        else
            j = j + 1
        end
    end
end

-- `]` that closes the `[` at `open` (nesting-aware), or nil.
local function matchBracket(line, open, to)
    local depth, j = 0, open
    while j <= to do
        local c = line:sub(j, j)
        if c == "\\" then j = j + 1
        elseif c == "[" then depth = depth + 1
        elseif c == "]" then
            depth = depth - 1
            if depth == 0 then return j end
        end
        j = j + 1
    end
end

-- Inline spans of line[from..to]. `base` colors the text that is not part of a span (heading text);
-- `isTable` makes `|` a punctuation token.
local function inline(toks, line, from, to, base, isTable)
    local i, plain = from, from
    local function flush(upTo)
        if base and upTo >= plain then push(toks, plain, upTo, base) end
    end
    local function emit(s, e, kind)
        flush(s - 1)
        push(toks, s, e, kind)
        i, plain = e + 1, e + 1
    end
    while i <= to do
        local nxt = line:find("[\\`%*_~%[!<hH|]", i)
        if not nxt or nxt > to then break end
        i = nxt
        local c = line:sub(i, i)
        local handled = false

        if c == "\\" then
            if i < to and line:sub(i + 1, i + 1):find("%p") then emit(i, i + 1, "escape"); handled = true end
        elseif c == "`" then
            local run = line:match("^`+", i)
            local close = line:find(run, i + #run, true)
            if close and close + #run - 1 <= to then emit(i, close + #run - 1, "string"); handled = true end
        elseif c == "*" or c == "_" or c == "~" then
            local run = #line:match("^%" .. c .. "+", i)
            local len = c == "~" and (run >= 2 and 2 or 0) or math.min(run, 3)
            if len > 0 then
                local delim = c:rep(len)
                local after = line:sub(i + len, i + len)
                local ok = i + len <= to and not after:find("%s")
                if c == "_" and line:sub(i - 1, i - 1):find("%w") then ok = false end
                local close = ok and findClose(line, i + len, to, delim)
                if close and c == "_" and line:sub(close + len, close + len):find("%w") then close = nil end
                if close and not line:sub(close - 1, close - 1):find("%s") then
                    emit(i, close + len - 1, c == "~" and "comment" or (len >= 2 and "builtin" or "constant"))
                    handled = true
                end
            end
        elseif c == "[" or (c == "!" and line:sub(i + 1, i + 1) == "[") then
            local image = c == "!"
            local open = image and i + 1 or i
            local close = matchBracket(line, open, to)
            if close and line:sub(close + 1, close + 1) == "(" then
                local rp = line:find(")", close + 2, true)
                if rp and rp <= to then
                    flush(i - 1)
                    if image then push(toks, i, i, "punct") end
                    push(toks, open, open, "punct")
                    span(toks, open + 1, close - 1, "function")
                    push(toks, close, close + 1, "punct")
                    span(toks, close + 2, rp - 1, "meta")
                    push(toks, rp, rp, "punct")
                    i, plain = rp + 1, rp + 1
                    handled = true
                end
            end
        elseif c == "<" then
            local auto = line:match("^<https?://[^%s>]+>", i)
            local comment = line:match("^<!%-%-.-%-%->", i)
            local tag = line:match("^</?%a[%w:%-]*[^>]*>", i)
            local m, kind = auto, "meta"
            if comment then m, kind = comment, "comment" elseif tag and not auto then m, kind = tag, "tag" end
            if m and i + #m - 1 <= to then emit(i, i + #m - 1, kind); handled = true end
        elseif c == "h" or c == "H" then
            local url = line:match("^[hH][tT][tT][pP][sS]?://[^%s<>]+", i)
            if url and not line:sub(i - 1, i - 1):find("%w") then
                url = url:gsub("[%.,;:!%?%)]+$", "")
                if i + #url - 1 <= to then emit(i, i + #url - 1, "meta"); handled = true end
            end
        elseif c == "|" and isTable then
            emit(i, i, "punct"); handled = true
        end

        if not handled then i = i + 1 end
    end
    flush(to)
end

---@param line string
---@param state string|nil
function M.tokenize(line, state)
    local toks, len = {}, #line

    -- inside a fenced code block
    if state then
        local ch, n, lang, sub = state:match("^([`~])(%d+)|([^|]*)|(.*)$")
        if ch then
            local close = line:match("^%s*(" .. (ch == "`" and "`+" or "~+") .. ")%s*$")
            if close and #close >= tonumber(n) then
                push(toks, 1, len, "punct")
                return toks, nil
            end
            local lexer = lang ~= "" and Syntax.get(lang) or nil
            if lexer then
                local t, s2 = lexer.tokenize(line, decode(sub))
                return t, ch .. n .. "|" .. lang .. "|" .. encode(s2)
            end
            return toks, state
        end
    end

    -- opening fence
    local ind, fence, info = line:match("^( *)(```+)%s*([^`]*)$")
    if not fence then ind, fence, info = line:match("^( *)(~~~+)%s*(.*)$") end
    if fence then
        local fs = #ind + 1
        push(toks, fs, fs + #fence - 1, "punct")
        local lang = info:match("^(%S+)")
        if lang then
            local ls = line:find(lang, fs + #fence, true)
            push(toks, ls, ls + #lang - 1, "type")
        end
        return toks, fence:sub(1, 1) .. #fence .. "|" .. (lang or ""):gsub("|", "") .. "|"
    end

    if not line:find("%S") then return toks, nil end

    local start = 1

    -- heading
    local hashes = line:match("^ ? ? ?(#+)%s") or line:match("^ ? ? ?(#+)$")
    if hashes and #hashes <= 6 then
        local hs = line:find("#", 1, true)
        push(toks, hs, hs + #hashes - 1, "punct")
        inline(toks, line, hs + #hashes, len, "keyword")
        return toks, nil
    end

    -- horizontal rule
    local bare = line:gsub("%s", "")
    if #bare >= 3 and (bare:match("^%-+$") or bare:match("^%*+$") or bare:match("^_+$")) then
        push(toks, 1, len, "comment")
        return toks, nil
    end

    -- table delimiter row
    if line:find("|", 1, true) and line:find("%-") and line:match("^%s*|?[%s:|%-]+$") then
        push(toks, 1, len, "punct")
        return toks, nil
    end

    -- link reference definition: [label]: url
    local ds, de, label, url = line:find("^%s*%[([^%]]+)%]:%s*(%S+)")
    if ds then
        local ls = line:find("[", 1, true)
        push(toks, ls, ls, "punct")
        push(toks, ls + 1, ls + #label, "function")
        push(toks, ls + #label + 1, ls + #label + 2, "punct")
        push(toks, de - #url + 1, de, "meta")
        inline(toks, line, de + 1, len, nil)
        return toks, nil
    end

    -- block quote markers
    local qs, qe = line:find("^ ? ? ?>[> ]*")
    if qs then
        local q = line:find(">", qs, true)
        if q and qe then
            push(toks, q, qe - (line:sub(qe, qe) == " " and 1 or 0), "operator")
            start = qe + 1
        end
    end

    -- list marker (+ task box)
    local ls, le = line:find("^%s*[-*+]%s+", start)
    if not ls then ls, le = line:find("^%s*%d+[.)]%s+", start) end
    if ls then
        local ms, me = line:find("[-*+%d][.)]?", ls)
        if ms and line:sub(ms, ms):find("%d") then ms, me = line:find("%d+[.)]", ls) end
        if ms and me then push(toks, ms, me, "operator") end
        start = le + 1
        local ts, te = line:find("^%[[ xX]%]%s", start)
        if ts then
            push(toks, ts, ts + 2, "constant")
            start = te + 1
        end
    end

    local t = line:match("^%s*(.-)%s*$")
    inline(toks, line, start, len, nil, t:sub(1, 1) == "|" or t:sub(-1) == "|")
    return toks, nil
end

return M
