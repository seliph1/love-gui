-- Dialog: ready-made modal message windows (the confirmation helper the tutorial's notepad built by hand).
--
--   GUI.Dialog.confirm(gui, { title = "Delete file", message = "This cannot be undone.", confirmText = "Delete",
--       danger = true, onConfirm = function() ... end })
--   GUI.Dialog.alert(gui, { title = "Saved", message = "The file was saved." })
--   GUI.Dialog.prompt(gui, { title = "Rename", message = "New name:", text = "untitled",
--       validate = function(text) return text ~= "" or false, "The name cannot be empty." end,
--       onSubmit = function(text) ... end })
--   GUI.Dialog.show(gui, { title = "Save changes?", message = "...", buttons = {
--       { text = "Save", value = "save", default = true }, { text = "Discard", value = "discard" },
--       { text = "Cancel", value = "cancel", cancel = true } }, onResult = function(value) ... end })
--
-- Every function opens a modal window, sized to the message, and returns it. The default button has the focus (Enter
-- presses it); Escape and the title bar's close button count as the button with `cancel = true`.
-- `show` options: title, message, buttons (`{ text, value, default, cancel, danger }`), icon (name in render/icons.lua),
--   w (default 360), modal (true), onResult(value) (the `value` of the pressed button; `nil` if the window is closed
--   and no button has `cancel`).
-- `confirm`: title, message, confirmText ("OK"), cancelText ("Cancel"), danger (red confirm button), defaultCancel
--   (focus "Cancel"), onConfirm(), onCancel(); also `onResult(boolean)`.
-- `alert`: title, message, okText ("OK"), onClose().
-- `prompt`: title, message, text, placeholder, confirmText, cancelText, validate(text) -> true | false [, message],
--   onSubmit(text), onCancel(). The message of a failed `validate` shows under the field and the dialog stays open.
-- The window emits "result" (`ev.value`) once, when the dialog is answered or closed.
local prefix = (...):match("^(.*)%.[^.]+$")
local Container = require(prefix .. ".container")
local Label = require(prefix .. ".label")
local Button = require(prefix .. ".button")
local TextInput = require(prefix .. ".text_input")
local base = prefix:gsub("%.widgets$", "")
local Text = require(base .. ".render.text")

local PAD, GAP, BUTTON_H = 12, 10, 28

---Button of `Dialog.show`.
---@class GUI.DialogButton
---@field text string
---@field value? any
---@field default? boolean
---@field cancel? boolean
---@field danger? boolean
---@field validate? fun(): boolean       # false keeps the dialog open

---Options of `Dialog.show`.
---@class GUI.DialogOptions
---@field title? string
---@field message? string
---@field buttons? GUI.DialogButton[]
---@field icon? string
---@field w? number
---@field modal? boolean
---@field onResult? fun(value: any)

---Options of `Dialog.confirm`.
---@class GUI.DialogConfirmOptions
---@field title? string
---@field message? string
---@field confirmText? string
---@field cancelText? string
---@field danger? boolean
---@field defaultCancel? boolean
---@field icon? string
---@field w? number
---@field onConfirm? fun()
---@field onCancel? fun()
---@field onResult? fun(confirmed: boolean)

---Options of `Dialog.alert`.
---@class GUI.DialogAlertOptions
---@field title? string
---@field message? string
---@field okText? string
---@field icon? string
---@field w? number
---@field onClose? fun()

---Options of `Dialog.prompt`.
---@class GUI.DialogPromptOptions
---@field title? string
---@field message? string
---@field text? string
---@field placeholder? string
---@field confirmText? string
---@field cancelText? string
---@field w? number
---@field validate? fun(text: string): boolean, string|nil
---@field onSubmit? fun(text: string)
---@field onCancel? fun()

---Message windows.
---@class GUI.DialogModule
local Dialog = {}

local DANGER = { 1, 0.45, 0.45 }

---Opens a modal dialog with the given buttons.
---@param gui GUI.Context
---@param opts GUI.DialogOptions
---@param build? fun(win: GUI.Window, content: GUI.Container): GUI.Element|nil, number|nil  # adds widgets under the message; returns the element to focus and the height it added
---@return GUI.Window
function Dialog.show(gui, opts, build)
    opts = opts or {}
    local w = opts.w or 360
    local buttons = opts.buttons or { { text = "OK", default = true, cancel = true } }
    local win = gui:createWindow({ title = opts.title or "", w = w, h = 160, modal = opts.modal ~= false,
        minW = 200, minH = 100, resizable = false, minimizable = false, maximizable = false,
        x = math.floor((gui.root.w - w) / 2), y = math.floor(gui.root.h / 3) })
    local content = win.content
    content:setLayout("flex", { direction = "column", gap = GAP, padding = PAD })

    local done = false
    local cancelValue
    for _, b in ipairs(buttons) do
        if b.cancel then cancelValue = b.value end
    end
    local function finish(value)
        if done then return end
        done = true
        win:emit("result", { value = value })
        win:close()
        if opts.onResult then opts.onResult(value) end
    end

    local message
    if opts.message and opts.message ~= "" then
        local head = content
        if opts.icon then
            head = content:add(Container.new({ transparent = true, layoutProps = { height = "auto" } }))
            head:setLayout("flex", { direction = "row", gap = GAP, align = "start" })
            head:add(Label.new({ icon = opts.icon, iconSize = 32, layoutProps = { width = 32, height = 32 } }))
        end
        message = head:add(Label.new({ text = opts.message, wrap = true, layoutProps = { grow = 1, height = "auto" } }))
    end
    local focus, extraH
    if build then focus, extraH = build(win, content) end

    local bottom = content:add(Container.new({ transparent = true, layoutProps = { height = BUTTON_H } }))
    bottom:setLayout("flex", { direction = "row", gap = 6, justify = "end" })
    local created = {}
    for i, b in ipairs(buttons) do
        local btn = bottom:add(Button.new({ text = b.text or "", layoutProps = { width = 90, height = BUTTON_H },
            style = b.danger and { fg = DANGER } or nil }))
        btn:on("action", function()
            if b.validate and not b.validate() then return end
            finish(b.value)
        end)
        created[i] = btn
        if b.default and not focus then focus = btn end
    end
    win.buttons = created

    win:on("close", function()
        if not done then
            done = true
            win:emit("result", { value = cancelValue })
            if opts.onResult then opts.onResult(cancelValue) end
        end
    end)
    win:on("keydown", function(ev)
        if ev.key == "escape" and not ev.defaultPrevented then win:close() end
    end)

    -- Size the window to the message: lay out once to know the content width, then wrap the text for it.
    gui:layout()
    local needed = 2 * PAD + BUTTON_H + GAP
    if message then
        local font = message:getFont()
        local textW = message.w
        local _, th = Text.measureWrapped(font, opts.message, math.max(1, textW))
        needed = needed + math.max(th, opts.icon and 32 or 0) + GAP
    end
    needed = needed + (extraH or 0)
    local chrome = win.h - content.h
    win:setSize(win.w, math.ceil(needed + chrome))
    gui:layout()
    if focus then focus:focus() end
    return win
end

---Yes/no style confirmation. `onConfirm` runs when the confirm button is pressed, `onCancel` otherwise.
---@param gui GUI.Context
---@param opts GUI.DialogConfirmOptions
---@return GUI.Window
function Dialog.confirm(gui, opts)
    opts = opts or {}
    return Dialog.show(gui, {
        title = opts.title or "Confirm", message = opts.message, icon = opts.icon, w = opts.w,
        buttons = {
            { text = opts.cancelText or "Cancel", value = false, cancel = true, default = opts.defaultCancel },
            { text = opts.confirmText or "OK", value = true, danger = opts.danger, default = not opts.defaultCancel },
        },
        onResult = function(value)
            local confirmed = value == true
            if confirmed then
                if opts.onConfirm then opts.onConfirm() end
            elseif opts.onCancel then
                opts.onCancel()
            end
            if opts.onResult then opts.onResult(confirmed) end
        end,
    })
end

---Message with a single button.
---@param gui GUI.Context
---@param opts GUI.DialogAlertOptions
---@return GUI.Window
function Dialog.alert(gui, opts)
    opts = opts or {}
    return Dialog.show(gui, {
        title = opts.title or "Notice", message = opts.message, icon = opts.icon, w = opts.w,
        buttons = { { text = opts.okText or "OK", value = true, default = true, cancel = true } },
        onResult = function() if opts.onClose then opts.onClose() end end,
    })
end

---Asks for a line of text.
---@param gui GUI.Context
---@param opts GUI.DialogPromptOptions
---@return GUI.Window
function Dialog.prompt(gui, opts)
    opts = opts or {}
    local input, errorLabel
    local win = Dialog.show(gui, {
        title = opts.title or "Input", message = opts.message, w = opts.w,
        buttons = {
            { text = opts.cancelText or "Cancel", value = false, cancel = true },
            { text = opts.confirmText or "OK", value = true, validate = function()
                if not opts.validate then return true end
                local ok, message = opts.validate(input:getText())
                if not ok then errorLabel:setText(message or "Invalid value.") end
                return ok and true or false
            end },
        },
        onResult = function(value)
            if value == true then
                if opts.onSubmit then opts.onSubmit(input:getText()) end
            elseif opts.onCancel then
                opts.onCancel()
            end
        end,
    }, function(_, content)
        input = content:add(TextInput.new({ text = opts.text or "", placeholder = opts.placeholder,
            layoutProps = { height = 26 } }))
        errorLabel = content:add(Label.new({ text = "", layoutProps = { height = "auto" }, style = { fg = DANGER } }))
        input:selectAll()
        return input, 26 + 14 + 2 * GAP
    end)
    input:on("submit", function() win.buttons[2]:activate() end)
    win.input = input
    return win
end

return Dialog
