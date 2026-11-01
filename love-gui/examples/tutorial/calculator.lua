local GUI = require("love-gui")

return function(gui)
    local win = gui:createWindow({ title = "Calculator", x = 40, y = 30, w = 240, h = 330, minW = 200, minH = 280 })
    win:setLayout("flex", { direction = "column", padding = 8, gap = 8 })

    local display = win:add(GUI.TextInput.new({ text = "0", readOnly = true, h = 40 }))

    -- Keypad: a grid of 4 columns and 5 equal rows.
    local keys = win:add(GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } }))
    keys:setLayout("grid", {
        columns = { "1fr", "1fr", "1fr", "1fr" },
        rows = { "1fr", "1fr", "1fr", "1fr", "1fr" },
        gap = 6,
    })

    -- Calculation state: accumulated value, pending operation and the number being typed.
    local acc, op, entry, fresh = 0.0, nil, "0", true

    local function show(text)
        entry = text
        display:setText(text)
    end

    local function format(n) return string.format("%.10g", n) end

    local function calculate()
        local b = tonumber(entry) or 0
        if op == "+" then acc = acc + b
        elseif op == "-" then acc = acc - b
        elseif op == "*" then acc = acc * b
        elseif op == "/" then
            if b == 0 then
                acc, op, fresh = 0, nil, true
                show("Error")
                return false
            end
            acc = acc / b
        else
            acc = b
        end
        show(format(acc))
        return true
    end

    local function digit(d)
        if fresh then show(d) else show(entry == "0" and d or entry .. d) end
        fresh = false
    end

    local function dot()
        if fresh then show("0."); fresh = false
        elseif not entry:find(".", 1, true) then show(entry .. ".") end
    end

    local function operator(o)
        if not fresh and not calculate() then return end
        acc = tonumber(entry) or 0
        op, fresh = o, true
    end

    local function equals()
        if op and not fresh and calculate() then op, fresh = nil, true end
    end

    local function clear()
        acc, op, fresh = 0, nil, true
        show("0")
    end

    local function key(text, action, props)
        props = props or {}
        local b = keys:add(GUI.Button.new({ text = text, layoutProps = { colSpan = props.colSpan } }))
        b:on("action", action)
        return b
    end

    key("C", clear, { colSpan = 3 })
    key("/", function() operator("/") end)
    for _, row in ipairs({ { "7", "8", "9", "*" }, { "4", "5", "6", "-" }, { "1", "2", "3", "+" } }) do
        for _, k in ipairs(row) do
            if k:match("%d") then key(k, function() digit(k) end) else key(k, function() operator(k) end) end
        end
    end
    key("0", function() digit("0") end, { colSpan = 2 })
    key(".", dot)
    key("=", equals)

    -- The digits also work from the keyboard (while the focus is inside this window).
    for d = 0, 9 do
        gui.keyboard:bind(tostring(d), function() digit(tostring(d)) end, { scope = win })
    end
    gui.keyboard:bind("escape", clear, { scope = win })

    return win
end
