-- Console: LogView + command field with history and command registry.
--
-- Type a line and press Enter: it is echoed in the log ("input" level), stored in the history
-- (Up/Down navigate) and executed. The first word is the command name, the rest are arguments
-- separated by spaces (quotes "..." group). Built-in commands: help, clear.
-- Props: prompt (default "> "), maxLines, maxHistory (default 100), showTime, echo (default true),
-- placeholder.
-- API: register(name, fn, help), unregister(name), execute(line), print/info/warn/error/success/
-- debug (go to the log), clear(), setHistory/getHistory. `fn(args, console)` may return text
-- (printed) or use console:print. Lua errors in the command become "error" lines.
-- Events: "command" ({ line, name, args, known }) on every executed line.
-- `Console.window(gui, props)` creates a window with the console already inside and returns (window, console).
local prefix = (...):match("^(.*)%.[^.]+$")
local Container = require(prefix .. ".container")
local TextInput = require(prefix .. ".text_input")
local LogView = require(prefix .. ".log_view")

---Properties of `GUI.Console.new`.
---@class GUI.ConsoleProps : GUI.ContainerProps
---@field prompt? string
---@field maxLines? integer
---@field maxHistory? integer
---@field showTime? boolean
---@field echo? boolean                  # echoes the typed line in the log (default true)
---@field placeholder? string

---@alias GUI.ConsoleCommand fun(args: string[], console: GUI.Console): any

---Command field (Up/Down walk through the history).
---@class GUI.ConsoleInput : GUI.TextInput
local ConsoleInput = TextInput:extend()

function ConsoleInput:handleEvent(ev)
    if ev.type == "keydown" and ev.target == self and (ev.key == "up" or ev.key == "down") then
        local console = self.console
        if console and console:_historyStep(ev.key == "up" and -1 or 1) then ev:preventDefault() end
        return
    end
    return TextInput.handleEvent(self, ev)
end

---Console interativo.
---@class GUI.Console : GUI.Container
---@field new fun(props?: GUI.ConsoleProps): GUI.Console
---@field log GUI.LogView
---@field input GUI.ConsoleInput
---@field commands table<string, { fn: GUI.ConsoleCommand, help: string|nil }>
---@field history string[]
local Console = Container:extend()
Console.defaultW, Console.defaultH = 480, 280

function Console:create(props)
    local el = Container.create(self, props)
    el.prompt = el.prompt or "> "
    el.maxHistory = el.maxHistory or 100
    if el.echo == nil then el.echo = true end
    el.commands, el.history = {}, {}
    el._histPos, el._draft = nil, ""
    el:setLayout("flex", { direction = "column", gap = 4, padding = 4 })

    el.log = el:add(LogView.new({
        maxLines = el.maxLines, showTime = el.showTime, layoutProps = { grow = 1 },
    }))
    el.input = el:add(ConsoleInput.new({
        placeholder = el.placeholder or "Type a command (help)", layoutProps = { height = 26, shrink = 0 },
    }))
    el.input.console = el
    el.input:on("submit", function(ev) el:submit() end)
    el.input:on("change", function() el._histPos = nil end)

    el:register("help", function(_, c) c:_printHelp() end, "lists the commands")
    el:register("clear", function(_, c) c:clear() end, "clears the log")
    return el
end

---------------------------------------------------------------------------
-- Log (delegated to the LogView)
---------------------------------------------------------------------------

---@param text any
---@param level? string
function Console:print(text, level) self.log:log(text, level) end
function Console:info(text) self.log:log(text, "info") end
function Console:warn(text) self.log:log(text, "warn") end
function Console:error(text) self.log:log(text, "error") end
function Console:success(text) self.log:log(text, "success") end
function Console:debug(text) self.log:log(text, "debug") end
function Console:clear() self.log:clear() end

---------------------------------------------------------------------------
-- Comandos
---------------------------------------------------------------------------

---Registers (or replaces) a command.
---@param name string
---@param fn GUI.ConsoleCommand
---@param help? string
function Console:register(name, fn, help)
    self.commands[name] = { fn = fn, help = help }
end

---@param name string
function Console:unregister(name)
    self.commands[name] = nil
end

function Console:_printHelp()
    local names = {}
    for name in pairs(self.commands) do names[#names + 1] = name end
    table.sort(names)
    self:print("Commands:")
    for _, name in ipairs(names) do
        local help = self.commands[name].help
        self:print("  " .. name .. (help and (" - " .. help) or ""))
    end
end

--- "a b \"c d\"" -> { "a", "b", "c d" }
---@param line string
---@return string[]
function Console.parse(line)
    local args, i, n = {}, 1, #line
    while i <= n do
        local c = line:sub(i, i)
        if c:match("%s") then
            i = i + 1
        elseif c == '"' then
            local close = line:find('"', i + 1, true)
            args[#args + 1] = line:sub(i + 1, (close or n + 1) - 1)
            i = (close or n) + 1
        else
            local s, e = line:find("^%S+", i)
            ---@cast s integer
            ---@cast e integer
            args[#args + 1] = line:sub(s, e)
            i = e + 1
        end
    end
    return args
end

---Executes a line as if it had been typed (without touching the text field).
---@param line string
function Console:execute(line)
    line = line:match("^%s*(.-)%s*$")
    if line == "" then return end
    if self.echo then self.log:log(self.prompt .. line, "input") end
    local args = Console.parse(line)
    local name = table.remove(args, 1)
    local cmd = self.commands[name]
    if cmd then
        local ok, result = pcall(cmd.fn, args, self)
        if not ok then
            self:error(tostring(result))
        elseif result ~= nil then
            self:print(result)
        end
    else
        self:error("unknown command: " .. name .. " (type help)")
    end
    self:emit("command", { line = line, name = name, args = args, known = cmd ~= nil })
end

---Reads the field, stores it in the history, clears and executes.
function Console:submit()
    local line = self.input:getText():match("^%s*(.-)%s*$")
    self.input:setText("", true)
    self._histPos = nil
    if line == "" then return end
    local h = self.history
    if h[#h] ~= line then
        h[#h + 1] = line
        if #h > self.maxHistory then table.remove(h, 1) end
    end
    self:execute(line)
end

---------------------------------------------------------------------------
-- History
---------------------------------------------------------------------------

---@return string[]
function Console:getHistory() return self.history end

---@param list string[]|nil
function Console:setHistory(list)
    self.history = list or {}
    self._histPos = nil
end

-- dir = -1 (previous) or 1 (next). Returns true if something changed.
function Console:_historyStep(dir)
    local h = self.history
    if #h == 0 then return false end
    if self._histPos == nil then
        if dir > 0 then return false end
        self._draft = self.input:getText()
        self._histPos = #h
    else
        local pos = self._histPos + dir
        if pos < 1 then pos = 1 end
        if pos > #h then
            self._histPos = nil
            self.input:setText(self._draft, true)
            return true
        end
        self._histPos = pos
    end
    self.input:setText(h[self._histPos], true)
    return true
end

---Focus on the command field.
function Console:focusInput()
    local ctx = self:getContext()
    if ctx then ctx.focus:set(self.input) end
end

---Creates a window with a Console and returns `(window, console)`.
---@param gui GUI.Context
---@param props? { title?: string, x?: number, y?: number, w?: number, h?: number, console?: GUI.ConsoleProps }
---@return GUI.Window win, GUI.Console console
function Console.window(gui, props)
    props = props or {}
    local win = gui:createWindow({
        title = props.title or "Console", x = props.x or 60, y = props.y or 60,
        w = props.w or 520, h = props.h or 320, minW = 240, minH = 140,
    })
    win.content:setLayout("flex", { direction = "column" })
    local cprops = props.console or {}
    cprops.layoutProps = { grow = 1 }
    local console = win:add(Console.new(cprops))
    console:focusInput()
    return win, console
end

return Console
