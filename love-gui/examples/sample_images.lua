-- Code-generated images (no files) for the gallery's "Images" page and for manual
-- tests: they show fitting (fit), cropping, atlas (region) and filtering.
local M = {}

-- 160x80: gradient with a border, diagonals and colored marks in the corners (the "cover" crop becomes obvious).
function M.test()
    local W, H = 160, 80
    local d = love.image.newImageData(W, H)
    d:mapPixel(function(x, y)
        if x < 2 or y < 2 or x >= W - 2 or y >= H - 2 then return 1, 1, 1, 1 end
        if math.abs(x / W - y / H) < 0.012 or math.abs(x / W - (1 - y / H)) < 0.012 then return 1, 1, 1, 1 end
        if x < 12 and y < 12 then return 1, 0.2, 0.2, 1 end
        if x >= W - 12 and y < 12 then return 0.2, 1, 0.2, 1 end
        if x < 12 and y >= H - 12 then return 0.2, 0.4, 1, 1 end
        if x >= W - 12 and y >= H - 12 then return 1, 1, 0.2, 1 end
        return x / W, y / H, 0.55, 1
    end)
    return love.graphics.newImage(d)
end

-- 8x8 pixel art (a face): with linear filtering it looks blurry, with "nearest" it is sharp.
function M.sprite()
    local rows = {
        "..####..", ".######.", "##.##.##", "########",
        "#.####.#", "##.##.##", ".######.", "..####..",
    }
    local d = love.image.newImageData(8, 8)
    d:mapPixel(function(x, y)
        if rows[y + 1]:sub(x + 1, x + 1) == "#" then return 1, 0.8 - y * 0.05, 0.2, 1 end
        return 0, 0, 0, 0
    end)
    return love.graphics.newImage(d)
end

-- 64x16 atlas with four 16x16 icons (circle, diamond, square, triangle) for `region`.
function M.atlas()
    local colors = { { 0.95, 0.35, 0.35 }, { 0.35, 0.8, 0.45 }, { 0.35, 0.55, 0.95 }, { 0.95, 0.8, 0.3 } }
    local d = love.image.newImageData(64, 16)
    d:mapPixel(function(x, y)
        local tile, lx = math.floor(x / 16), x % 16
        local cx, cy = lx - 7.5, y - 7.5
        local inside
        if tile == 0 then inside = cx * cx + cy * cy < 49
        elseif tile == 1 then inside = math.abs(cx) + math.abs(cy) < 8
        elseif tile == 2 then inside = lx > 2 and lx < 13 and y > 2 and y < 13
        else inside = y > 1 and math.abs(cx) < (y - 1) * 0.55 end
        if not inside then return 0, 0, 0, 0 end
        local c = colors[tile + 1]
        return c[1], c[2], c[3], 1
    end)
    return love.graphics.newImage(d)
end

return M
