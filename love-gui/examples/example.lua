local GUI = require ("love-gui")

local window = GUI.Window.new({
    name = "Example",
    title = "Example",
    w = 600, h = 500,
    --opacity = 0.5,
    --resizable = false
    --overflow = "auto",
})

--window.content:setOverflow("auto")
window.content:setLayout("flex", {
    direction="column",
    padding=5,
    gap=5,
    align="stretch",
    --wrap=true,
})
--window.content:setLayout("grid", { columns = {80, "2fr", 40, "2fr"}, gap =5, padding=5 })

local function addbuttons(element, amount)
    amount = amount or 5
    for i=1, amount do
    element:add(GUI.Button.new({
        text = tostring(i),
        w=50, h=20,
        --layoutProps = { height = "auto", width = "auto"},
        --layoutProps = { height = 20, width = 50},
        layoutProps = { grow = 50}
        --opacity = 0.5,
    }))
    end
end

addbuttons(window, 10)
window:add(GUI.Label.new({
    text="The [color=red]quick[/color] brown fox jumps over the lazy dog",
    markup=true,
    margin=0
}))
addbuttons(window)


local modal = GUI.Window.new({
    title="Modal"
})
modal:setVisible(false)

return {
    build = function(context)
        context:setTheme("classic")
        context:getWindowManager():add(window)
        context:getWindowManager():add(modal)
    end
}