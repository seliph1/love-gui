---@diagnostic disable
local GUI = require("love-gui")
local H = require("love-gui.testing.helpers")
local A = require("love-gui.testing.assertions")
local Dialog = GUI.Dialog

local T = {}

local function newCtx()
    local ctx = H.newCtx({ width = 600, height = 500 })
    return ctx
end

T["dialog: confirm runs onConfirm for the confirm button and onCancel for the other"] = function()
    local ctx = newCtx()
    local log = {}
    local function open()
        return Dialog.confirm(ctx, { title = "Delete", message = "Really delete this file?", confirmText = "Delete", danger = true,
            onConfirm = function() log[#log + 1] = "confirm" end, onCancel = function() log[#log + 1] = "cancel" end,
            onResult = function(v) log[#log + 1] = tostring(v) end })
    end
    local win = open()
    A.eq(win.title, "Delete")
    A.eq(win.buttons[2].text, "Delete")
    win.buttons[2]:activate()
    A.truthy(win:isDestroyed())
    win = open()
    win.buttons[1]:activate()
    A.eq(table.concat(log, ","), "confirm,true,cancel,false")
end

T["dialog: the default button has the focus; defaultCancel moves it"] = function()
    local ctx = newCtx()
    local win = Dialog.confirm(ctx, { message = "Sure?" })
    A.truthy(win.buttons[2]:isFocused())
    local win2 = Dialog.confirm(ctx, { message = "Sure?", defaultCancel = true })
    A.truthy(win2.buttons[1]:isFocused())
end

T["dialog: Escape and the close button count as cancel"] = function()
    local ctx = newCtx()
    local results = {}
    local win = Dialog.confirm(ctx, { message = "Sure?", onResult = function(v) results[#results + 1] = v end })
    ctx:keypressed("escape", "escape", false)
    A.truthy(win:isDestroyed())
    A.eq(results[1], false)
    local win2 = Dialog.confirm(ctx, { message = "Sure?", onResult = function(v) results[#results + 1] = v end })
    win2:close()
    A.eq(results[2], false)
    A.eq(#results, 2, "answered once")
end

T["dialog: the window is modal and sized to the message"] = function()
    local ctx = newCtx()
    local short = Dialog.alert(ctx, { message = "Hi" })
    local longText = string.rep("This is a long message that has to wrap over several lines. ", 6)
    local long = Dialog.alert(ctx, { message = longText })
    ctx:update(0)
    ctx:layout()
    A.truthy(long.h > short.h, "longer messages get taller windows")
    local bottom = long.content.children[#long.content.children]
    A.truthy(bottom.y + bottom.h <= long.content.h + 1, "the buttons stay inside the window")
    local msg = long.content.children[1]
    A.truthy(msg.y + msg.h <= bottom.y + 1, "the message does not overlap the buttons")
end

T["dialog: alert has one button that closes it"] = function()
    local ctx = newCtx()
    local closed = 0
    local win = Dialog.alert(ctx, { title = "Saved", message = "Done.", onClose = function() closed = closed + 1 end })
    A.eq(#win.buttons, 1)
    win.buttons[1]:activate()
    A.eq(closed, 1)
    A.truthy(win:isDestroyed())
end

T["dialog: show returns the value of the pressed button and emits result once"] = function()
    local ctx = newCtx()
    local got = {}
    local win = Dialog.show(ctx, { title = "Save?", message = "Unsaved changes.", buttons = {
        { text = "Save", value = "save", default = true }, { text = "Discard", value = "discard" },
        { text = "Cancel", value = "cancel", cancel = true } }, onResult = function(v) got[#got + 1] = v end })
    local results = H.counter(win, "result")
    win.buttons[2]:activate()
    A.eq(got[1], "discard")
    A.eq(results.n, 1)
    A.eq(results.last.value, "discard")
    local win2 = Dialog.show(ctx, { message = "x", buttons = { { text = "A", value = 1 }, { text = "B", value = 2, cancel = true } },
        onResult = function(v) got[#got + 1] = v end })
    win2:close()
    A.eq(got[2], 2, "closing answers with the cancel button's value")
    local win3 = Dialog.show(ctx, { message = "x", buttons = { { text = "A", value = 1 } }, onResult = function(v) got[#got + 1] = v end })
    win3:close()
    A.eq(got[3], nil)
    A.eq(#got, 2, "no cancel button: closing gives nil (nothing stored)")
end

T["dialog: a modal dialog blocks the windows behind it"] = function()
    local ctx = newCtx()
    local back = ctx:createWindow({ title = "Back", x = 10, y = 10, w = 200, h = 150 })
    ctx:update(0)
    ctx:layout()
    local win = Dialog.alert(ctx, { message = "Hold on" })
    ctx:update(0)
    ctx:layout()
    A.truthy(win.buttons[1]:isFocused())
    win.buttons[1]:activate()
    ctx:update(0)
    A.falsy(win.buttons[1]:isFocused())
    A.falsy(back:isDestroyed())
end

T["dialog: prompt validates before closing and returns the text"] = function()
    local ctx = newCtx()
    local submitted, cancelled
    local win = Dialog.prompt(ctx, { title = "Rename", message = "New name:", text = "old",
        validate = function(text)
            if text == "" then return false, "The name cannot be empty." end
            return true
        end,
        onSubmit = function(text) submitted = text end, onCancel = function() cancelled = true end })
    A.truthy(win.input:isFocused())
    A.eq(win.input:getText(), "old")
    win.input:setText("", true)
    win.buttons[2]:activate()
    A.falsy(win:isDestroyed(), "an invalid value keeps the dialog open")
    A.eq(submitted, nil)
    local errorLabel = win.content.children[#win.content.children - 1]
    A.eq(errorLabel.text, "The name cannot be empty.")
    win.input:setText("new", true)
    win.input:emit("submit", { text = "new" }) -- Enter in the field presses OK
    A.eq(submitted, "new")
    A.truthy(win:isDestroyed())
    A.eq(cancelled, nil)

    local win2 = Dialog.prompt(ctx, { message = "x", onCancel = function() cancelled = true end })
    win2.buttons[1]:activate()
    A.truthy(cancelled)
end

T["dialog: draws with and without an icon"] = function()
    local ctx = newCtx()
    Dialog.alert(ctx, { message = "Plain" })
    Dialog.confirm(ctx, { message = "Pick one", danger = true })
    Dialog.prompt(ctx, { message = "Name:" })
    ctx:update(0)
    ctx:layout()
    ctx:draw()
end

return T
