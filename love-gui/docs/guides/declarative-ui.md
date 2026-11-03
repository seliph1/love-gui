# Declarative UI & Layout Loading Guide

`love-gui` includes a powerful declarative UI loader that lets you declare interfaces, windows, layouts, styles, data bindings, and shortcuts as pure data (Lua tables or JSON files). This cleanly separates visual structure from application logic.

---

## 1. Lua DSL (`GUI.build`)

Create complex trees declaratively using `GUI.build(spec, opts)`. The builder returns the root element and a `refs` table containing every element tagged with an `id`:

```lua
local root, refs = GUI.build({
    type = "Window",
    title = "Character Sheet",
    x = 100, y = 80, w = 360, h = 260,
    layout = { "flex", direction = "column", gap = 8, padding = 12 },
    children = {
        {
            type = "Label",
            text = "Character Name:",
            layoutProps = { height = "auto" }
        },
        {
            type = "TextInput",
            id = "nameInput",
            text = "Arthur Pendragon",
            h = 32
        },
        {
            type = "Flex",
            direction = "row",
            justify = "end",
            gap = 8,
            layoutProps = { height = 32 },
            children = {
                {
                    type = "Button",
                    id = "cancelBtn",
                    text = "Cancel",
                    w = 80
                },
                {
                    type = "Button",
                    id = "saveBtn",
                    text = "Save",
                    icon = "disk",
                    w = 80,
                    on = {
                        action = "onSaveClicked"
                    }
                }
            }
        }
    }
}, {
    context = gui,
    handlers = {
        onSaveClicked = function(ev, el, refs)
            print("Saved name:", refs.nameInput:getText())
        end
    }
})
```

---

## 2. Accessing Elements via `refs`

Every node specifying an `id` is stored in the returned `refs` dictionary:

```lua
refs.nameInput:setText("Galahad")
refs.cancelBtn:on("action", function()
    root:close()
end)
```

---

## 3. Two-Way Data Binding (`bind`)

You can bind widget properties directly to a Lua state table using `bind`:

```lua
local gameState = {
    volume = 0.75,
    fullscreen = true,
}

local ui, refs = GUI.build({
    type = "Container",
    w = 260, h = 180,
    layout = { "flex", direction = "column", gap = 10, padding = 12 },
    children = {
        {
            type = "Slider",
            min = 0, max = 1,
            bind = "volume" -- Reads and writes gameState.volume
        },
        {
            type = "Checkbox",
            text = "Fullscreen",
            bind = "fullscreen" -- Reads and writes gameState.fullscreen
        }
    }
}, {
    state = gameState
})
```

---

## 4. Loading External JSON Layouts (`GUI.loadLayout`)

Store your screen definitions in `.json` files:

```json
{
  "type": "Window",
  "title": "Inventory",
  "w": 320,
  "h": 400,
  "layout": { "type": "flex", "direction": "column", "gap": 8, "padding": 12 },
  "children": [
    {
      "type": "Label",
      "text": "Items:",
      "layoutProps": { "height": "auto" }
    },
    {
      "type": "List",
      "id": "itemList",
      "layoutProps": { "grow": 1 }
    }
  ]
}
```

Load the file in Lua:

```lua
local invWin, refs = GUI.loadLayout("assets/ui/inventory.json", {
    context = gui
})

refs.itemList:setItems({ "Health Potion", "Iron Sword", "Magic Wand" })
```

---

## 5. Registering Custom Components (`GUI.registerComponent`)

Define reusable UI templates and instantiate them like native widgets in declarative layouts:

```lua
-- Register a reusable labeled field component:
GUI.registerComponent("FormField", function(props, build)
    return build({
        type = "Container",
        layoutProps = { height = "auto" },
        layout = { "flex", direction = "column", gap = 4 },
        children = {
            { type = "Label", text = props.label, layoutProps = { height = "auto" } },
            { type = "TextInput", id = props.inputId, placeholder = props.placeholder, h = 30 }
        }
    })
end)

-- Use it in declarative trees:
local form, refs = GUI.build({
    type = "Container",
    children = {
        { type = "FormField", label = "Email Address", inputId = "emailInput", placeholder = "user@domain.com" },
        { type = "FormField", label = "Password", inputId = "passInput", placeholder = "••••••••" }
    }
})
```

