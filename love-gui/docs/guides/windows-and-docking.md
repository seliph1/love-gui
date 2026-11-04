# Windows & Docking Guide

`love-gui` includes a desktop-class window management and IDE docking system, supporting floating draggable windows, modal dialogs, virtual workspaces, edge docking, and tab grouping.

---

## 1. Creating Windows

Create managed windows using `gui:createWindow(opts)`:

```lua
local win = gui:createWindow({
    title = "Scene Hierarchy",
    icon = "folder",
    x = 40, y = 40,
    w = 300, h = 420,
    resizable = true,
    minimizable = true,
    maximizable = true,
    closable = true
})

-- Configure window layout:
win:setLayout("flex", { direction = "column", padding = 10, gap = 8 })
win:add(GUI.Label.new({ text = "Elements:", layoutProps = { height = "auto" } }))
```

### Window Capabilities

- **Title Bar**: Double-clicking the title bar toggles between maximized and restored size.
- **Borders**: Dragging the borders or corners resizes the window smoothly.
- **Z-Order Stacking**: Clicking any window immediately promotes it to the front of the screen.
- **Snapping**: When dragging near screen edges or other windows, edges snap together cleanly.

---

## 2. Modal Windows & Dialogs

Modal windows dim the background application with a dark backdrop and intercept all input, preventing interaction with windows underneath until dismissed.

### Opening Custom Modals

```lua
local modal = gui:createWindow({
    title = "Confirm Action",
    w = 320, h = 160,
    modal = true,       -- Activates modal overlay
    resizable = false,
    minimizable = false,
    maximizable = false
})
```

### Ready-made Dialog Helpers

Use `GUI.Dialog` for common alerts, confirmations, and text prompts without manual window management:

```lua
-- Simple Alert:
GUI.Dialog.alert(gui, {
    title = "Export Complete",
    message = "Assets exported to /dist successfully."
})

-- Yes/No Confirmation:
GUI.Dialog.confirm(gui, {
    title = "Delete Level",
    message = "Are you sure you want to delete Level 4? This action cannot be undone.",
    confirmText = "Delete",
    danger = true,
    onConfirm = function()
        deleteLevel(4)
    end
})

-- Text Prompt:
GUI.Dialog.prompt(gui, {
    title = "New Profile",
    message = "Enter your profile nickname:",
    text = "Player 1",
    onSubmit = function(name)
        createProfile(name)
    end
})
```

---

## 3. The Docking System (`GUI.Dock`)

`love-gui` provides full IDE-style docking (similar to Blender, Unreal Engine, Godot, or VS Code):

### Docking Concepts

1. **Edge Docking**: Drag a window by its title bar towards any screen border (left, right, top, bottom). A colored preview rectangle indicates the drop zone. Releasing docks the window into that quadrant.
2. **Tab Grouping**: Drag a window over another window's center compass icon. Releasing merges both windows into a tabbed notebook container.
3. **Splitters**: An interactive divider (`DockSplitter`) appears between docked panels. Dragging the splitter smoothly adjusts the proportional space between panes.
4. **Undocking**: Dragging a docked window's tab title bar pulls it back out into a free-floating window.

### Disabling Docking for Specific Windows

If a window should only ever float (such as a floating tooltip or inspector), disable docking:

```lua
local floatingTool = gui:createWindow({
    title = "Color Swatches",
    dockable = false, -- Opt out of docking previews and drops
    w = 180, h = 240
})
```

---

## 4. Virtual Workspaces

States ("workspaces") allow partitioning windows across virtual screens (e.g. "Scene Editor", "Script Editor", "Debug Console"). The same `workspace` tag also works on plain elements: see [The Workspace System](architecture-lifecycle.md#the-workspace-system).

```lua
-- Tag windows with workspace IDs:
local levelEditorWin = gui:createWindow({
    title = "Tilemap",
    workspace = "editor"
})

local scriptEditorWin = gui:createWindow({
    title = "Script View",
    workspace = "code"
})

-- Switch active workspace:
gui:setWorkspace("code")   -- Hides tilemap, displays script view
gui:setWorkspace("editor") -- Hides script view, displays tilemap
```

`ctx:createWindow` tags a window with the state active at creation. Use `allWorkspaces = true` for a window that must appear in every state.

