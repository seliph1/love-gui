-- ImageViewer: interactive image viewer widget with pinch-to-zoom, wheel zoom and panning.
local prefix = (...):match("^(.*)%.[^.]+$")
local Image = require(prefix .. ".image")

---Interactive image viewer widget with pinch-to-zoom and pan support.
---@class GUI.ImageViewer : GUI.Image
local ImageViewer = Image:extend()

function ImageViewer:create(props)
    props = props or {}
    if props.zoomable == nil then props.zoomable = true end
    return Image.create(self, props)
end

return ImageViewer

