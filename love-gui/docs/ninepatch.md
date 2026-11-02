# Guia e Referência do 9-Patch (NinePatch)

O **9-patch** (ou *9-slice*) é a técnica fundamental usada no `love-gui` para permitir que sprites de pixel art de tamanho fixo (ex: 24x24 px) preencham elementos de qualquer dimensão na tela (ex: 300x120 px) **sem esticar ou distorcer os cantos e relevos**.

---

## 1. O Conceito Visual

O sprite original é dividido em **9 fatias** por 4 linhas de corte (as margens):

```text
       <- l ->|                     |<- r ->
       +------+---------------------+------+   ---
       | Canto|     Borda Topo      | Canto|    t
       | (fixo)      (estica X)     | (fixo)   ---
       +------+---------------------+------+   ---
       |Borda |                     |Borda |
       |Esq.  |       Centro        |Dir.  |
       |(esti-|   (estica X e Y)    |(esti-|
       |ca Y) |                     |ca Y) |
       +------+---------------------+------+   ---
       | Canto|     Borda Base      | Canto|    b
       | (fixo)      (estica X)     | (fixo)   ---
       +------+---------------------+------+
```

* **4 Cantos (Corners):** Preservam o tamanho original (escala 1:1). Todo o chanfro, cantos arredondados e detalhes não repetíveis devem ficar aqui.
* **4 Bordas (Edges):** Só esticam (ou repetem) em um único eixo:
  * Topo e Base: crescem na horizontal (X).
  * Esquerda e Direita: crescem na vertical (Y).
* **Centro (Centre):** Estica ou repete em ambos os eixos (X e Y) para preencher o miolo do componente.

---

## 2. Sintaxe das Margens

As margens indicam quantos pixels a partir de cada extremidade do sprite original pertencem aos cantos/bordas:

```lua
{ esquerda, topo, direita, base }   -- (l, t, r, b)
```

| Formato | Exemplo | Significado | Quando usar |
|---|---|---|---|
| **Número único** | `m = 8` | Margem uniforme `{ 8, 8, 8, 8 }` | Botões, painéis e janelas quadradas |
| **Tabela 4 lados** | `m = { 0, 5, 0, 5 }` | Margens customizadas `{ l, t, r, b }` | Elementos direcionais (scrollbars, abas) |
| **Zero** | `m = 0` | Sem fatiamento (tamanho fixo 1:1) | Ícones, checkboxes, setas e cursores |

---

## 3. Estrutura no `layout.lua` dos Temas

Nos temas baseados em sprite-sheet (como `template` e `moon`), o `layout.lua` usa a função auxiliar `states()` para posicionar as células:

```lua
states(skin, lista_estados, largura, altura, margens, extras)
```

* **`skin`** *(string)*: Nome do componente (`"button"`, `"panel"`, `"input"`, etc.).
* **`lista_estados`** *(tabela)*: Estados que compartilham essa dimensão (ex: `{ "normal", "hover", "pressed" }`).
* **`largura, altura`** *(números)*: Tamanho original da célula no arquivo `sheet.png` (em pixels).
* **`margens`** *(número ou tabela)*: As margens do 9-patch `{ l, t, r, b }` ou número único.
* **`extras`** *(tabela opcional)*: Configurações extras de desenho (ex: `{ tile = "all", tone = "button" }`).

### Exemplos Práticos do `layout.lua`

#### Exemplo A: Botão Quadrado com Margens Uniformes
```lua
states("button", { "normal", "hover", "pressed" }, 24, 24, 8, { tone = "button" })
```
* Sprite de 24x24 px.
* Margem de 8 px em todos os lados (`l8 t8 r8 b8`).
* Os cantos de 8x8 px nunca deformam; o miolo de 8x8 px estica para o tamanho do texto.

#### Exemplo B: Scrollbar Vertical (Só estica na vertical)
```lua
states("scrollVThumb", { "normal" }, 16, 16, { 0, 5, 0, 5 }, { tone = "button" })
```
* Sprite de 16x16 px.
* `esquerda = 0` e `direita = 0`: Como a barra vertical tem largura fixa de 16 px, ela não precisa esticar nos lados.
* `topo = 5` e `base = 5`: As pontas superior e inferior mantêm 5 px fixos.
* Os 6 pixels do meio (16 - 5 - 5 = 6) esticam para cima e para baixo.

#### Exemplo C: Aba Ativa que se conecta ao Corpo
```lua
states("tabActive", { "normal" }, 24, 24, { 8, 8, 8, 0 }, { tone = "panel" })
```
* `base = 0`: A aba não tem borda na base, conectando-se diretamente ao corpo da aba (`tabBody`) logo abaixo.

#### Exemplo D: Ícone Fixo
```lua
states("close", { "normal", "hover", "pressed" }, 16, 14, 0, { glyph = "x" })
```
* `margens = 0`: O botão de fechar é desenhado exatamente no seu tamanho nativo de 16x14 px.

---

## 4. Repetição em Ladrilho (`tile`) vs Alongamento

Por padrão, o centro e as bordas de uma fatia 9-patch são **esticados** (alongados). Em pixel art, esticar uma textura ou dither gera pixels borrados ou desproporcionais.

Para resolver isso, usa-se a propriedade `tile`:

```lua
-- Sem tile (padrão): estica o miolo e as bordas
states("button", ..., 8)

-- tile = true: repete o CENTRO em ladrilho (as bordas esticam)
states("panel", ..., 8, { tile = true })

-- tile = "all": repete o CENTRO e as BORDAS ao longo do seu eixo
states("toolbar", ..., 8, { tile = "all" })
states("scrollVTrack", ..., { 0, 4, 0, 4 }, { tile = "all" })
```

> [!NOTE]
> **Performance:** O `love-gui` otimiza células com `tile` automaticamente. Na primeira vez que uma célula ladrilhada é desenhada, ela é gravada em um pequeno Canvas com wrap `repeat`, custando **uma única chamada de desenho (draw call)** para preencher toda a área, em vez de uma chamada por repetição.

---

## 5. Uso Direto na API Lua (`render/ninepatch.lua`)

Se você for instanciar um 9-patch manualmente em seu código ou componente customizado:

```lua
local GUI = require("love-gui")

-- A partir de uma imagem completa com margem uniforme
local np1 = GUI.NinePatch.new(image, 6)

-- Com margens assimétricas { left, top, right, bottom }
local np2 = GUI.NinePatch.new(image, { 4, 6, 4, 8 })

-- A partir de uma região de um atlas/sprite-sheet
local np3 = GUI.NinePatch.new(sheet, 6, {
    region = { x = 32, y = 0, w = 24, h = 24 },
    tile = "all"
})

-- Desenhando na tela
np3:draw(x, y, width, height)
```

---

## 6. Cheatsheet / Consulta Rápida

| Objetivo | Margens recomendadas | Opção `tile` |
|---|---|---|
| Janela, Painel, Diálogo | `8` (ou tamanho dos cantos) | `tile = true` ou `"all"` |
| Botão interativo | `4` a `8` | padrão (esticado) |
| Campo de texto / Input | `4` a `6` | padrão |
| Barra de título / Toolbar | `{ margem, margem, margem, margem }` | `tile = "all"` |
| Scrollbar vertical (trilho/polegar) | `{ 0, topo, 0, base }` | `tile = "all"` no trilho |
| Scrollbar horizontal (trilho/polegar)| `{ esquerda, 0, direita, 0 }` | `tile = "all"` no trilho |
| Checkbox, Radio, Seta, Ícone | `0` (sem esticar) | nenhum |

