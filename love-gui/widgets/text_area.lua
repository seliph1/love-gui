-- TextArea: campo de texto multilinha com quebra automática e rolagem vertical.
-- Mesmas props/eventos do TextInput, exceto "submit" (Enter insere uma quebra de linha).
-- Props extras: rows (linhas visíveis na altura preferida, padrão 4), wrap (padrão true;
-- false = sem quebra, com rolagem horizontal).
local prefix = (...):match("^(.*)%.[^.]+$")
local TextInput = require(prefix .. ".text_input")

---Campo de texto multilinha (props de `GUI.TextInputProps`; `rows` padrão 4, `wrap` padrão true).
---@class GUI.TextArea : GUI.TextInput
---@field new fun(props?: GUI.TextInputProps): GUI.TextArea
local TextArea = TextInput:extend()
TextArea.styleName = "textarea" -- estilo próprio (herda de `input` no classic)
TextArea.defaultW, TextArea.defaultH = 200, 80
TextArea.multiline = true
TextArea.rows = 4

return TextArea
