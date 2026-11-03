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

-- 16x16 RPG potion bottle with glass shine, cork and glowing liquid (nearest filter).
function M.potion(theme)
    local themeColors = {
        red   = { fill = { 0.95, 0.25, 0.35, 1 }, hi = { 1.0, 0.65, 0.72, 1 }, dark = { 0.55, 0.1, 0.16, 1 } },
        blue  = { fill = { 0.25, 0.58, 0.98, 1 }, hi = { 0.65, 0.88, 1.0, 1 },  dark = { 0.12, 0.24, 0.62, 1 } },
        green = { fill = { 0.25, 0.84, 0.45, 1 }, hi = { 0.68, 1.0, 0.76, 1 },  dark = { 0.08, 0.44, 0.18, 1 } },
        gold  = { fill = { 0.98, 0.78, 0.22, 1 }, hi = { 1.0, 0.96, 0.65, 1 },  dark = { 0.58, 0.40, 0.08, 1 } },
    }
    local col = themeColors[theme or "red"] or themeColors.red
    local palette = {
        ["#"] = { 0.12, 0.12, 0.16, 1 },
        ["c"] = { 0.75, 0.50, 0.28, 1 },
        ["C"] = { 0.55, 0.34, 0.18, 1 },
        ["g"] = { 0.75, 0.88, 0.95, 0.85 },
        ["h"] = col.hi,
        ["l"] = col.fill,
        ["d"] = col.dark,
        ["w"] = { 1.0, 1.0, 1.0, 0.95 },
    }
    local rows = {
        "......####......",
        "......#cc#......",
        "......#CC#......",
        ".....##gg##.....",
        "....#gggggg#....",
        "...#gwwhhhll#...",
        "..#gwwhhllllll#.",
        "..#gwllllllllld#",
        ".#gwlllllllllld#",
        ".#gwlllllllllld#",
        ".#gwlllllllllld#",
        ".#ggwllllllllld#",
        "..#gglllllllld#.",
        "..#ddddddddddd#.",
        "...###########..",
        "................",
    }
    local d = love.image.newImageData(16, 16)
    for y = 0, 15 do
        local line = rows[y + 1]
        for x = 0, 15 do
            local ch = line:sub(x + 1, x + 1)
            local c = palette[ch]
            if c then
                d:setPixel(x, y, c[1], c[2], c[3], c[4] or 1)
            else
                d:setPixel(x, y, 0, 0, 0, 0)
            end
        end
    end
    local img = love.graphics.newImage(d)
    img:setFilter("nearest", "nearest")
    return img
end

-- 16x16 steel sword with golden crossguard and pommel jewel.
function M.sword()
    local palette = {
        ["#"] = { 0.12, 0.12, 0.16, 1 },
        ["b"] = { 0.85, 0.90, 0.98, 1 },
        ["B"] = { 0.58, 0.68, 0.80, 1 },
        ["s"] = { 0.36, 0.44, 0.55, 1 },
        ["g"] = { 0.96, 0.78, 0.22, 1 },
        ["G"] = { 0.66, 0.46, 0.12, 1 },
        ["r"] = { 0.68, 0.22, 0.18, 1 },
        ["R"] = { 0.96, 0.35, 0.28, 1 },
    }
    local rows = {
        "..............#b",
        ".............#bb",
        "............#bbB",
        "...........#bbB#",
        "..........#bbB#.",
        ".........#bbB#..",
        "........#bbB#...",
        ".......#bbB#....",
        "......#bbB#.....",
        "..##.##bB#......",
        ".#gg#ggB#.......",
        ".#gGggG#........",
        "..#Grg#.........",
        "...#r#..........",
        "...#R#..........",
        "....#...........",
    }
    local d = love.image.newImageData(16, 16)
    for y = 0, 15 do
        local line = rows[y + 1]
        for x = 0, 15 do
            local ch = line:sub(x + 1, x + 1)
            local c = palette[ch]
            if c then
                d:setPixel(x, y, c[1], c[2], c[3], c[4] or 1)
            else
                d:setPixel(x, y, 0, 0, 0, 0)
            end
        end
    end
    local img = love.graphics.newImage(d)
    img:setFilter("nearest", "nearest")
    return img
end

-- 16x16 knight crest shield.
function M.shield()
    local palette = {
        ["#"] = { 0.12, 0.12, 0.16, 1 },
        ["g"] = { 0.96, 0.80, 0.25, 1 },
        ["G"] = { 0.68, 0.50, 0.12, 1 },
        ["b"] = { 0.28, 0.55, 0.92, 1 },
        ["B"] = { 0.16, 0.32, 0.62, 1 },
        ["w"] = { 1.0, 1.0, 1.0, 0.95 },
    }
    local rows = {
        "..############..",
        ".#gggggggggggg#.",
        "#gggggggggggggg#",
        "#ggbbbbwwbbbbgG#",
        "#ggbbbwwwwbbbgG#",
        "#ggbbbbwwbbbbgG#",
        "#ggbwwwwwwwwbgG#",
        "#ggbbbbwwbbbbgG#",
        "#ggbbbbwwbbbbgG#",
        ".#ggbbbwwbbbgG#.",
        "..#ggbbwwbbgG#..",
        "...#ggbwwbgG#...",
        "....#ggwwgG#....",
        ".....#gggg#.....",
        "......#gg#......",
        ".......##.......",
    }
    local d = love.image.newImageData(16, 16)
    for y = 0, 15 do
        local line = rows[y + 1]
        for x = 0, 15 do
            local ch = line:sub(x + 1, x + 1)
            local c = palette[ch]
            if c then
                d:setPixel(x, y, c[1], c[2], c[3], c[4] or 1)
            else
                d:setPixel(x, y, 0, 0, 0, 0)
            end
        end
    end
    local img = love.graphics.newImage(d)
    img:setFilter("nearest", "nearest")
    return img
end

return M
