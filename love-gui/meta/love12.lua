---@meta
-- =============================================================================
-- Stubs of APIs exclusive to LÖVE 12.0
-- =============================================================================
-- The LuaLS addon (sumneko/LuaCATS-love2d) still describes the LÖVE 11.x API,
-- so functions introduced/renamed in 12.0 show up as "undefined field".
-- This file (loaded as a *library*, never at runtime — see ---@meta) declares
-- those functions only so the editor stops flagging them.
--
-- Regras:
--   * Only include what the project really uses AND LuaLS really underlines.
--   * Do NOT include APIs that already exist in 11.x (e.g. love.data.* exists since 11.0).
--   * When reusing types (e.g. love.Text), use the ones already defined by the 11.x addon
--     to avoid a "duplicate class" warning.
--
-- To add more: run the game in the editor, see what gets underlined and
-- declare it here. Common 12.0 candidates:
--   love.graphics.newGpuBuffer / readback / setStencilState
--   love.filesystem.openFile / getFullCommonPath
-- =============================================================================

---Creates a drawable text object (renamed from `love.graphics.newText` in 12.0).
---@param font love.Font          # font used for the text
---@param text? string|table      # initial text; table = colored fragments
---@return love.Text              # reuses the Text type already defined by the 11.x addon
function love.graphics.newTextBatch(font, text) end

---Mounts a full path of the OS file system into the virtual filesystem (12.0).
---@param path string                          # absolute path on the OS
---@param mountpoint string                    # virtual mount point ("" = root)
---@param permissions? "read"|"readwrite"      # access permission (default "read")
---@return boolean success
function love.filesystem.mountFullPath(path, mountpoint, permissions) end

---@class love.WindowSettings
---@field vsync? number|integer|boolean

---Changes the window dimensions and/or settings without recreating the context if possible.
---@param width number                         # window width in pixels
---@param height number                        # window height in pixels
---@param flags? love.WindowSettings|table     # table of window options/flags (e.g. vsync, fullscreen)
---@return boolean success
function love.window.updateMode(width, height, flags) end

---Configures a common stencil usage mode, changing the internal state and color masks.
---@param mode string # "draw" (writes to the buffer) | "test" (tests if == value) | "off" (disables).
---@param value? number # The stencil value (1 to 255) used when mode is "draw" or "test".
function love.graphics.setStencilMode(mode, value) end

---Finely configures the stencil state machine of the graphics pipeline.
---@param action string # What to do with the value ("replace", "keep", "increment", etc).
---@param compare string # The comparison mode ("always", "equal", "notequal", "greater", "less").
---@param value? number # The value (1 to 255) to write or test.
function love.graphics.setStencilState(action, compare, value) end

---Opens a native OS file dialog (open/save/folder). Asynchronous.
---@param type string # Dialog type: "openfile" | "savefile" | "openfolder" | "openshell".
---@param callback fun(files: string[], filtername: string, err: string) # Called when the dialog closes.
---@param settings? table # Opcoes: title, accept, cancel, defaultname, filters, multiselect, attachtowindow.
function love.window.showFileDialog(type, callback, settings) end

---Reads back the data of a texture (Canvas/Image) to the CPU as ImageData.
---Replaces Canvas:newImageData(), which was deprecated in 12.0.
---@param texture love.Texture # The texture (e.g. Canvas) to read.
---@param slice? number # The layer/face of the array/cubemap (1-based). Default 1.
---@param mipmap? number # The mipmap level to read (1-based). Default 1.
---@param x? number # x corner of the region to read. Default 0.
---@param y? number # y corner of the region to read. Default 0.
---@param width? number # Width of the region. Default = texture width.
---@param height? number # Height of the region. Default = texture height.
---@return love.ImageData imagedata # The pixels read from the texture.
function love.graphics.readbackTexture(texture, slice, mipmap, x, y, width, height) end
