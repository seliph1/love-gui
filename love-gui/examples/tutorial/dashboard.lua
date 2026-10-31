local GUI = require("love-gui")

-- Classic application layout: header, sidebar, content and footer.
-- Resize the window: the content takes all the space that is left.
return function(gui)
    local win = gui:createWindow({ title = "Dashboard", x = 30, y = 30, w = 480, h = 320, minW = 320, minH = 200 })
    win:setLayout("flex", { direction = "column", gap = 4, padding = 4 })

    -- Header: fixed height, title on the left and a button on the right.
    local header = win:add(GUI.Container.new({ layoutProps = { height = 36 } }))
    header:setLayout("flex", { direction = "row", gap = 8, padding = 6 })
    header:add(GUI.Label.new({ text = "My application", layoutProps = { grow = 1 } }))
    local quit = header:add(GUI.Button.new({ text = "Quit", layoutProps = { width = 60 } }))
    quit:on("action", function() win:close() end)

    -- Body: fixed-width sidebar + content that grows.
    local body = win:add(GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } }))
    body:setLayout("flex", { direction = "row", gap = 4 })

    local sidebar = body:add(GUI.Container.new({ layoutProps = { width = 120 } }))
    sidebar:setLayout("flex", { direction = "column", gap = 4, padding = 6 })

    local content = body:add(GUI.Container.new({ layoutProps = { grow = 1 } }))
    content:setLayout("flex", { direction = "column", padding = 10 })
    local text = content:add(GUI.Label.new({ text = "", wrap = true, layoutProps = { height = "auto" } }))

    local footer = win:add(GUI.Container.new({ layoutProps = { height = 24 } }))
    footer:setLayout("flex", { direction = "row", padding = { left = 8, right = 8, top = 2, bottom = 2 } })
    local status = footer:add(GUI.Label.new({ text = "Ready", layoutProps = { grow = 1 } }))

    local pages = {
        { "Home", "Welcome! This text wraps by itself when the window gets narrow." },
        { "Profile", "The user's profile would go here." },
        { "Help", "Drag the window's edges to see the layout rearrange itself." },
    }
    for _, page in ipairs(pages) do
        local b = sidebar:add(GUI.Button.new({ text = page[1], h = 28 }))
        b:on("action", function()
            text:setText(page[2])
            status:setText("Page: " .. page[1])
        end)
    end
    text:setText(pages[1][2])

    return win
end
