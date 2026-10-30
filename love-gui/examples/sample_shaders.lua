-- Shaders de exemplo para o widget Image (página "Imagens" da galeria). Todos recebem `amount`
-- (0..1, intensidade) e alguns usam `time`, que o próprio Image envia a cada quadro.
local M = {}

local HEADER = "uniform float amount;\nuniform float time;\n"

local sources = {
    -- cinza proporcional a `amount`
    grayscale = HEADER .. [[
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            vec4 p = Texel(tex, uv) * color;
            float g = dot(p.rgb, vec3(0.299, 0.587, 0.114));
            return vec4(mix(p.rgb, vec3(g), amount), p.a);
        }
    ]],
    -- tom sépia
    sepia = HEADER .. [[
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            vec4 p = Texel(tex, uv) * color;
            vec3 s = vec3(dot(p.rgb, vec3(0.393, 0.769, 0.189)),
                          dot(p.rgb, vec3(0.349, 0.686, 0.168)),
                          dot(p.rgb, vec3(0.272, 0.534, 0.131)));
            return vec4(mix(p.rgb, s, amount), p.a);
        }
    ]],
    invert = HEADER .. [[
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            vec4 p = Texel(tex, uv) * color;
            return vec4(mix(p.rgb, vec3(1.0) - p.rgb, amount), p.a);
        }
    ]],
    -- ondulação animada (usa `time`)
    wave = HEADER .. [[
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            uv.x += sin(uv.y * 24.0 + time * 4.0) * 0.03 * amount;
            uv.y += cos(uv.x * 24.0 + time * 3.0) * 0.03 * amount;
            return Texel(tex, uv) * color;
        }
    ]],
    -- mosaico: de 128 células (amount 0) até 6 (amount 1)
    pixelate = HEADER .. [[
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            float cells = mix(128.0, 6.0, amount);
            uv = (floor(uv * cells) + 0.5) / cells;
            return Texel(tex, uv) * color;
        }
    ]],
    -- aberração cromática: separa os canais R e B
    chromatic = HEADER .. [[
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            float d = 0.025 * amount;
            vec4 c = Texel(tex, uv);
            float r = Texel(tex, uv + vec2(d, 0.0)).r;
            float b = Texel(tex, uv - vec2(d, 0.0)).b;
            return vec4(r, c.g, b, c.a) * color;
        }
    ]],
    -- pulso de brilho animado
    pulse = HEADER .. [[
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            vec4 p = Texel(tex, uv) * color;
            float k = 1.0 + amount * 0.6 * sin(time * 3.0);
            return vec4(p.rgb * k, p.a);
        }
    ]],
}

M.names = { "grayscale", "sepia", "invert", "wave", "pixelate", "chromatic", "pulse" }

local cache = {}

-- Shader compilado (cache por nome). Retorna nil, erro se a compilação falhar.
function M.get(name)
    if cache[name] == nil then
        local ok, sh = pcall(love.graphics.newShader, sources[name])
        cache[name] = ok and sh or false
        if not ok then cache[name .. ":err"] = sh end
    end
    if not cache[name] then return nil, cache[name .. ":err"] end
    return cache[name]
end

return M
