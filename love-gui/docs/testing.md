# Testes e depuração

## Executar a suíte

```text
love . --test      # raiz do repositório; código de saída 0 se tudo passar
```

No Windows use `lovec.exe` para ver a saída no terminal. A lista de suítes está em
`testing/init.lua`; cada módulo retorna `{ ["nome do teste"] = function() ... end }` e usa
`testing/assertions.lua` (`A.eq`, `A.truthy`, `A.falsy`, `A.errors`).

| Suíte | Cobre |
|---|---|
| `test_element`, `test_context` | árvore, ciclos, destruição, geometria, ciclo do quadro |
| `test_input` | hit-testing, hover, clique, captura, foco, propagação |
| `test_render`, `test_theme`, `test_ninepatch` | renderer, clipping (inclusive com `love.graphics` real), temas |
| `test_layout` | absoluto, flex, grid, âncoras, limites e containers vazios |
| `test_widgets`, `test_widgets_adv`, `test_text` | widgets básicos, avançados, edição de texto |
| `test_window` | ordem, arraste, redimensionamento, estados |
| `test_animation`, `test_keyboard` | animações, Tab e atalhos |
| `test_integration` | janelas + widgets + layout + foco + captura combinados (só API pública) |
| `test_debug` | overlay e utilitários de depuração |

`testing/helpers.lua` oferece um `love.graphics` falso (`H.newCtx`, `H.click`) para testes que
não precisam de pixels; os testes marcados "real" desenham num Canvas e leem os pixels.

### Convenções para testes de integração
- Use só eventos de entrada (`ctx:mousepressed`, `ctx:textinput`, `ctx:keypressed`...) e `ctx:update(0)`.
- Calcule posições de clique a partir de `el:getGlobalBounds()`, não de números fixos do tema.
- Termine verificando que foco, hover e captura não ficaram presos (`ctx.focus.focused`,
  `ctx.input.hovered`, `ctx.input.captured`).

## Modo de depuração

```lua
gui:setDebug(true)                       -- liga o overlay (desenhado por último em gui:draw())
gui:setDebug({ labels = true })          -- opções: bounds, clip, info, labels, stats (FPS e memória do GC)
gui:setDebug(false)

print(GUI.Debug.dump(gui))               -- árvore em texto: * foco, > hover, # captura
print(GUI.Debug.describe(el))            -- tipo:nome, posição local/global, tamanho, flags
print(GUI.Debug.path(el))                -- raiz > ... > el
GUI.Debug.effectiveClip(el)              -- x, y, w, h do recorte herdado, ou nil
```

No demo (`love .`), **F12** alterna o overlay. Cores: cinza = limites; amarelo = elemento
sob o cursor; laranja = área de clipping efetiva desse elemento; verde = foco de teclado;
magenta = captura do mouse. O painel no canto inferior esquerdo mostra a posição do mouse,
o elemento sob o cursor (coordenadas locais e globais, flags), o clip, o caminho na árvore,
o foco e a captura. O overlay não altera a árvore nem o estado gráfico do aplicativo.

Limitações: o overlay não mostra a ordem de desenho nem o custo por elemento; elementos
ocultos não são desenhados; o painel usa fonte fixa de 12 px.
