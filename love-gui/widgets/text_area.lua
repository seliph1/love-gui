-- TextArea: multiline text field with automatic wrapping and vertical scrolling.
-- Same props/events as TextInput, except "submit" (Enter inserts a line break).
-- Extra props: rows (visible rows at the preferred height, default 4), wrap (default true;
-- false = no wrapping, with horizontal scrolling).
local prefix = (...):match("^(.*)%.[^.]+$")
local TextInput = require(prefix .. ".text_input")

---Multiline text field (props of `GUI.TextInputProps`; `rows` default 4, `wrap` default true).
---@class GUI.TextArea : GUI.TextInput
---@field new fun(props?: GUI.TextInputProps): GUI.TextArea
local TextArea = TextInput:extend()
TextArea.styleName = "textarea" -- own style (inherits from `input` in classic)
TextArea.defaultW, TextArea.defaultH = 200, 80
TextArea.multiline = true
TextArea.rows = 4

return TextArea
