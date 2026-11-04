-- FileDialog: modal dialog to open, save or choose a folder.
--
--   GUI.FileDialog.show(gui, {
--       mode = "open",                       -- "open" | "save" | "directory"
--       title = "Open file",
--       dir = "",                            -- initial folder (relative to the adapter's root)
--       name = "note.txt",                   -- initial name (save)
--       filters = { { name = "Text", patterns = { "*.txt", "*.md" } }, { name = "All", patterns = { "*" } } },
--       fs = GUI.FileDialog.loveFs("documents"),  -- where to list from (default: the whole love.filesystem)
--       onSelect = function(path) ... end,   -- path relative to the adapter's root, with "/"
--       onCancel = function() ... end,
--   })
--
-- Returns the modal window (`GUI.Window`), which emits "select" (`ev.path`) and "cancel"; one of the two
-- fires only once when closing. Double-clicking a folder enters it; double-click/Enter on a
-- file confirms. In "save" mode, typing a name with no extension appends the current filter's (if
-- it is of the "*.ext" kind) and overwriting an existing file asks for confirmation (`confirmOverwrite = false`
-- disables). In "directory" mode it confirms the selected folder, or the current folder if nothing is
-- selected. Extra props: w, h (480×360), showHidden (files starting with "."; default false).
--
-- Look: the default is the plain, minimal dialog (text-only list, "Up" button). `rich = true` switches
-- to a richer one: icons per file type (see `FileDialog.iconFor`), icon buttons with tooltips, file
-- sizes in the list (when the adapter reports `size`), a refresh button and an item-count / selection
-- summary line. Behavior, events and options are identical in both looks.
--
-- Adapter (`fs`): `list(dir) -> { { name = "a.txt", isDir = false [, size = 123] }, ... }` and
-- `exists(path) -> "file" | "directory" | nil`. The default `loveFs(root)` uses love.filesystem (only the
-- data directory and the game folder); for system folders, write an adapter on top of
-- nativefs/lfs. Paths are always strings with "/" and no leading "/"; "" is the root.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.widgets$", "")
local Button = require(prefix .. ".button")
local Label = require(prefix .. ".label")
local TextInput = require(prefix .. ".text_input")
local List = require(prefix .. ".list")
local Dropdown = require(prefix .. ".dropdown")
local Container = require(prefix .. ".container")
local Style = require(base .. ".render.style")

---@class GUI.FileFilter
---@field name string
---@field patterns string[]

---@class GUI.FileEntry
---@field name string
---@field isDir boolean
---@field size? number                 # bytes (files only; optional)

---@class GUI.FileSystemAdapter
---@field list fun(dir: string): GUI.FileEntry[]
---@field exists fun(path: string): "file"|"directory"|nil

---Options of `FileDialog.show`.
---@class GUI.FileDialogOptions
---@field mode? "open"|"save"|"directory"
---@field title? string
---@field dir? string
---@field name? string
---@field filters? GUI.FileFilter[]
---@field fs? GUI.FileSystemAdapter
---@field onSelect? fun(path: string)
---@field onCancel? fun()
---@field confirmOverwrite? boolean
---@field showHidden? boolean
---@field rich? boolean               # icons, sizes, icon buttons and a summary line (default false: minimal look)
---@field w? number
---@field h? number

---@class GUI.FileDialogModule
local FileDialog = {}

---------------------------------------------------------------------------
-- Paths, filters and adapter (pure)
---------------------------------------------------------------------------

---@param dir string
---@param name string
---@return string
function FileDialog.join(dir, name)
    if dir == "" then return name end
    return (dir:gsub("/+$", "")) .. "/" .. name
end

---Folder that contains `path` ("" at the root).
---@param path string
---@return string
function FileDialog.parent(path)
    return (path:gsub("/+$", ""):match("^(.*)/[^/]*$")) or ""
end

---Removes leading/trailing "/" and "." and ".." segments, without leaving the root.
---@param path string
---@return string
function FileDialog.normalize(path)
    local parts = {}
    for part in path:gmatch("[^/\\]+") do
        if part == ".." then parts[#parts] = nil
        elseif part ~= "." then parts[#parts + 1] = part end
    end
    return table.concat(parts, "/")
end

local function globToPattern(glob)
    return "^" .. glob:lower():gsub("[%^%$%(%)%%%.%[%]%+%-]", "%%%0"):gsub("%*", ".*"):gsub("%?", ".") .. "$"
end

---Does the name match any of the patterns (`*` and `?`, case-insensitive)? With no patterns, it matches everything.
---@param name string
---@param patterns string[]|nil
---@return boolean
function FileDialog.matches(name, patterns)
    if not patterns or #patterns == 0 then return true end
    name = name:lower()
    for _, g in ipairs(patterns) do
        if name:find(globToPattern(g)) then return true end
    end
    return false
end

---Adapter over `love.filesystem` (or `impl`, with `getDirectoryItems` and `getInfo`), with `root` as the root.
---@param root? string
---@param impl? table
---@return GUI.FileSystemAdapter
function FileDialog.loveFs(root, impl)
    root = root or ""
    local function full(path) return path == "" and root or FileDialog.join(root, path) end
    local a = {}
    function a.exists(path)
        local info = (impl or love.filesystem).getInfo(full(path))
        return info and (info.type == "directory" and "directory" or "file") or nil
    end
    function a.list(dir)
        local fsys = impl or love.filesystem
        local out = {}
        for _, name in ipairs(fsys.getDirectoryItems(full(dir))) do
            local info = fsys.getInfo(full(FileDialog.join(dir, name)))
            local isDir = info ~= nil and info.type == "directory"
            out[#out + 1] = { name = name, isDir = isDir, size = (not isDir and info) and info.size or nil }
        end
        return out
    end
    return a
end

-- Extension (lowercase, no dot) -> icon of the built-in "fatcow" set.
local EXT_ICON = {}
for icon, exts in pairs({
    page_white_text = "txt md log cfg ini rtf",
    page_white_code = "lua js ts json xml html css glsl frag vert py sh bat yml yaml toml",
    page_white_c = "c h cpp hpp",
    page_white_picture = "png jpg jpeg gif bmp tga dds webp svg ico",
    music = "mp3 ogg wav flac mod xm it s3m",
    film = "mp4 avi mkv webm ogv mov",
    page_white_zip = "zip rar 7z tar gz love",
    page_white_acrobat = "pdf",
    page_white_gear = "exe dll so dylib",
    font = "ttf otf fnt",
    table = "csv tsv",
    database = "db sqlite sql",
}) do
    for ext in exts:gmatch("%S+") do EXT_ICON[ext] = icon end
end

---Icon name (render/icons.lua) for a directory entry, by extension.
---@param name string
---@param isDir? boolean
---@return string
function FileDialog.iconFor(name, isDir)
    if isDir then return "folder" end
    return EXT_ICON[(name:match("%.([^./]+)$") or ""):lower()] or "page_white"
end

---Human-readable size: "512 B", "1.5 KB", "3.2 MB"...
---@param bytes number
---@return string
function FileDialog.formatSize(bytes)
    if bytes < 1024 then return ("%d B"):format(bytes) end
    local units = { "KB", "MB", "GB", "TB" }
    local v, i = bytes / 1024, 1
    while v >= 1024 and i < #units do v, i = v / 1024, i + 1 end
    return ("%.1f %s"):format(v, units[i])
end

---Entries of `dir` filtered and sorted (folders first, case-insensitive).
---@param fs GUI.FileSystemAdapter
---@param dir string
---@param patterns? string[]
---@param showHidden? boolean
---@param foldersOnly? boolean
---@return GUI.FileEntry[]
function FileDialog.entries(fs, dir, patterns, showHidden, foldersOnly)
    local out = {}
    for _, e in ipairs(fs.list(dir)) do
        local visible = showHidden or e.name:sub(1, 1) ~= "."
        if visible and (e.isDir or (not foldersOnly and FileDialog.matches(e.name, patterns))) then
            out[#out + 1] = e
        end
    end
    table.sort(out, function(a, b)
        if a.isDir ~= b.isDir then return a.isDir end
        return a.name:lower() < b.name:lower()
    end)
    return out
end

-- "*.txt" -> ".txt"; anything else -> nil.
local function filterExtension(filter)
    for _, g in ipairs(filter and filter.patterns or {}) do
        local ext = g:match("^%*(%.[%w_]+)$")
        if ext then return ext end
    end
end

---------------------------------------------------------------------------
-- Dialog
---------------------------------------------------------------------------

local AUTO = { height = "auto" }
local TITLES = { open = "Open", save = "Save as", directory = "Choose folder" }
local CONFIRM = { open = "Open", save = "Save", directory = "Choose" }
-- Rich look only.
local TITLE_ICONS = { open = "folder", save = "diskette", directory = "folder_go" }
local OK_ICONS = { open = "folder_go", save = "diskette", directory = "tick" }

local function row(parent, height)
    local r = parent:add(Container.new({ transparent = true, layoutProps = { height = height or "auto" } }))
    r:setLayout("flex", { direction = "row", gap = 6, align = "stretch" })
    return r
end

---@param gui GUI.Context
---@param opts? GUI.FileDialogOptions
---@return GUI.Window
function FileDialog.show(gui, opts)
    opts = opts or {}
    local mode = opts.mode or "open"
    local fs = opts.fs or FileDialog.loveFs()
    local filters = opts.filters
    local rich = opts.rich == true
    local w, h = opts.w or 480, opts.h or 360
    local cur = FileDialog.normalize(opts.dir or "")
    ---@type GUI.FileEntry[]
    local entries = {}
    local done = false

    local win = gui:createWindow({ title = opts.title or TITLES[mode], w = w, h = h, modal = true,
        minW = 320, minH = 240, minimizable = false, maximizable = false,
        icon = rich and TITLE_ICONS[mode] or nil,
        x = math.floor((gui.root.w - w) / 2), y = math.floor((gui.root.h - h) / 3) })
    win.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })

    -- Current path
    local pathRow = row(win)
    local up, refreshBtn
    if rich then
        up = pathRow:add(Button.new({ icon = "arrow_up", tooltip = "Up one folder", layoutProps = { width = 30 } }))
        refreshBtn = pathRow:add(Button.new({ icon = "arrow_refresh", tooltip = "Refresh", layoutProps = { width = 30 } }))
    else
        up = pathRow:add(Button.new({ text = "Up", layoutProps = { width = 64 } }))
    end
    local pathInput = pathRow:add(TextInput.new({ layoutProps = { grow = 1 } }))

    local list = win:add(List.new({ layoutProps = { grow = 1 }, reorderable = false,
        rowHeight = rich and 22 or nil }))
    if rich then
        -- Icon + name on the left, size (files) dimmed on the right.
        list.renderItem = function(r, item, _, x, y, rw, rh, fg)
            local pad = list:getStyle("padding", 6)
            local font = Style.font(list, r)
            local dim = { fg[1], fg[2], fg[3], (fg[4] or 1) * 0.6 }
            local sizeW = 0
            if item.size then
                local label = FileDialog.formatSize(item.size)
                sizeW = font:getWidth(label) + pad
                r:printIn(label, x, y, rw - pad, rh, "right", dim, font)
            end
            r:iconText(item.icon, item.text, x + pad, y, rw - 2 * pad - sizeW, rh, "left", fg, font, nil, 6)
        end
    end
    local message = win:add(Label.new({ text = "", layoutProps = AUTO, style = { fg = "@textDisabled" } }))

    local nameInput
    if mode ~= "directory" then
        local nameRow = row(win)
        nameRow:add(Label.new({ text = "Name:", layoutProps = { width = 50, height = "auto" } }))
        nameInput = nameRow:add(TextInput.new({ text = opts.name or "", layoutProps = { grow = 1 } }))
    end

    local bottom = row(win, 28)
    local filterDD
    if filters and #filters > 0 then
        local names = {}
        for i, f in ipairs(filters) do names[i] = f.name end
        filterDD = bottom:add(Dropdown.new({ options = names, selected = 1, layoutProps = { grow = 1 } }))
    else
        bottom:add(Label.new({ text = "", layoutProps = { grow = 1 } }))
    end
    local cancel = bottom:add(Button.new({ text = "Cancel", icon = rich and "cancel" or nil,
        layoutProps = { width = rich and 100 or 90 } }))
    local ok = bottom:add(Button.new({ text = CONFIRM[mode], icon = rich and OK_ICONS[mode] or nil,
        layoutProps = { width = rich and 100 or 90 } }))

    local function currentFilter()
        return filters and filters[filterDD and filterDD:getSelected() or 1]
    end

    -- "3 folders, 5 files" (rich look only).
    local function summary()
        if #entries == 0 then return "Empty folder" end
        local folders = 0
        for _, e in ipairs(entries) do if e.isDir then folders = folders + 1 end end
        local files = #entries - folders
        local parts = {}
        if folders > 0 then parts[#parts + 1] = folders .. (folders == 1 and " folder" or " folders") end
        if files > 0 then parts[#parts + 1] = files .. (files == 1 and " file" or " files") end
        return table.concat(parts, ", ")
    end

    local function refresh()
        entries = FileDialog.entries(fs, cur, currentFilter() and currentFilter().patterns,
            opts.showHidden, mode == "directory")
        local items = {}
        for i, e in ipairs(entries) do
            if rich then
                items[i] = { text = e.name, icon = FileDialog.iconFor(e.name, e.isDir), size = e.size }
            else
                items[i] = { text = e.isDir and (e.name .. "/") or e.name }
            end
        end
        list:setItems(items)
        pathInput:setText("/" .. cur, true)
        message:setText(rich and summary() or "")
    end

    local function navigate(dir)
        dir = FileDialog.normalize(dir)
        if fs.exists(dir) ~= "directory" and dir ~= "" then
            message:setText("Folder not found: /" .. dir)
            return
        end
        cur = dir
        refresh()
    end

    local function finish(path)
        done = true
        win:emit("select", { path = path })
        win:close()
        if opts.onSelect then opts.onSelect(path) end
    end

    local function confirm()
        if mode == "directory" then
            local i = list:getSelectedIndex()
            finish(i and entries[i] and FileDialog.join(cur, entries[i].name) or cur)
            return
        end
        local name = nameInput:getText():gsub("^%s+", ""):gsub("%s+$", "")
        if name == "" then nameInput:focus() return end
        local path = FileDialog.join(cur, name)
        local kind = fs.exists(path)
        if kind == "directory" then
            navigate(path)
            nameInput:setText("", true)
            return
        end
        if mode == "open" then
            if kind == "file" then finish(path) else message:setText("File not found: " .. name) end
            return
        end
        -- save: appends the filter's extension when the name has none
        if not name:find("%.[^/]+$") then
            local ext = filterExtension(currentFilter())
            if ext then name = name .. ext; path = FileDialog.join(cur, name); kind = fs.exists(path) end
        end
        if kind == "file" and opts.confirmOverwrite ~= false then
            local dlg = gui:createWindow({ title = "Replace file", w = 320, h = 120, modal = true,
                resizable = false, minimizable = false, maximizable = false,
                x = math.floor((gui.root.w - 320) / 2), y = math.floor((gui.root.h - 120) / 3) })
            dlg.content:setLayout("flex", { direction = "column", gap = 8, padding = 10 })
            dlg:add(Label.new({ text = name .. " already exists. Replace?", wrap = true, layoutProps = { grow = 1 } }))
            local r = row(dlg, 28)
            local no = r:add(Button.new({ text = "Cancel", layoutProps = { grow = 1 } }))
            local yes = r:add(Button.new({ text = "Replace", layoutProps = { grow = 1 } }))
            no:on("action", function() dlg:close() end)
            yes:on("action", function() dlg:close() finish(path) end)
            return
        end
        finish(path)
    end

    up:on("action", function() navigate(FileDialog.parent(cur)) end)
    if refreshBtn then refreshBtn:on("action", refresh) end
    pathInput:on("submit", function() navigate(pathInput:getText()) end)
    if filterDD then filterDD:on("change", refresh) end
    list:on("change", function()
        local e = entries[list:getSelectedIndex() or 0]
        if e and nameInput and not e.isDir then nameInput:setText(e.name, true) end
        if rich and e then
            message:setText(e.size and (e.name .. "  —  " .. FileDialog.formatSize(e.size)) or e.name)
        end
    end)
    list:on("activate", function(ev)
        local e = entries[ev.index]
        if not e then return end
        if e.isDir then navigate(FileDialog.join(cur, e.name)) else confirm() end
    end)
    ok:on("action", confirm)
    cancel:on("action", function() win:close() end)
    if nameInput then nameInput:on("submit", confirm) end
    win:on("keydown", function(ev)
        if ev.key == "escape" and not ev.defaultPrevented then win:close() end
    end)
    win:on("close", function()
        if done then return end
        done = true
        win:emit("cancel")
        if opts.onCancel then opts.onCancel() end
    end)

    refresh()
    if nameInput then nameInput:focus() else list:focus() end
    return win
end

return FileDialog
