-- Console: LogView + campo de comando com histórico e registro de comandos.
--
-- Digite uma linha e pressione Enter: ela é ecoada no log (nível "input"), guardada no histórico
-- (Cima/Baixo navegam) e executada. A primeira palavra é o nome do comando, o resto são argumentos
-- separados por espaço (aspas "..." agrupam). Comandos embutidos: help, clear.
-- Props: prompt (padrão "> "), maxLines, maxHistory (padrão 100), showTime, echo (padrão true),
-- placeholder.
-- API: register(name, fn, help), unregister(name), execute(line), print/info/warn/error/success/
-- debug (vão para o log), clear(), setHistory/getHistory. `fn(args, console)` pode devolver texto
-- (impresso) ou usar console:print. Erros de Lua no comando viram linhas "error".
-- Eventos: "command" ({ line, name, args, known }) a cada linha executada.
-- `Console.window(gui, props)` cria uma janela já com o console dentro e devolve (window, console).
local prefix = (...):match("^(.*)%.[^.]+$")
local Container = require(prefix .. ".container")
local TextInput = require(prefix .. ".text_input")
local LogView = require(prefix .. ".log_view")

---Propriedades de `GUI.Console.new`.
---@class GUI.ConsoleProps : GUI.ContainerProps
---@field prompt? string
---@field maxLines? integer
---@field maxHistory? integer
---@field showTime? boolean
---@field echo? boolean                  # ecoa a linha digitada no log (padrão true)
---@field placeholder? string

---@alias GUI.ConsoleCommand fun(args: string[], console: GUI.Console): any

---Campo de comando (Cima/Baixo percorrem o histórico).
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
        placeholder = el.placeholder or "Digite um comando (help)", layoutProps = { height = 26 },
    }))
    el.input.console = el
    el.input:on("submit", function(ev) el:submit() end)
    el.input:on("change", function() el._histPos = nil end)

    el:register("help", function(_, c) c:_printHelp() end, "lista os comandos")
    el:register("clear", function(_, c) c:clear() end, "limpa o log")
    return el
end

---------------------------------------------------------------------------
-- Log (delegado ao LogView)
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

---Registra (ou substitui) um comando.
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
    self:print("Comandos:")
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

---Executa uma linha como se tivesse sido digitada (sem tocar no campo de texto).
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
        self:error("comando desconhecido: " .. name .. " (digite help)")
    end
    self:emit("command", { line = line, name = name, args = args, known = cmd ~= nil })
end

---Lê o campo, guarda no histórico, limpa e executa.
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
-- Histórico
---------------------------------------------------------------------------

---@return string[]
function Console:getHistory() return self.history end

---@param list string[]|nil
function Console:setHistory(list)
    self.history = list or {}
    self._histPos = nil
end

-- dir = -1 (anterior) ou 1 (próximo). Devolve true se algo mudou.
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

---Foco no campo de comando.
function Console:focusInput()
    local ctx = self:getContext()
    if ctx then ctx.focus:set(self.input) end
end

---Cria uma janela com um Console e devolve `(janela, console)`.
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
