# AGENTS.md — Instruções para Agentes de IA

> **REGRA OBRIGATÓRIA DE ESCOPO:** A versão ativa em desenvolvimento de **Hord Slayer** é o porte **LÖVE2D (Lua / LÖVE 11.5)** localizado exclusivamente em **`love-app/`**.

## Arquivos Legados (Somente Leitura)

Os arquivos e diretórios abaixo na raiz pertencem à versão **HTML5 / Canvas 2D antiga**, descontinuada por limitações de desempenho:

- `index.html`
- `src/`
- `css/`
- `style.css`
- `Hord.io.html` (protótipo pré-git)

Eles permanecem no repositório **apenas como referência visual/mecânica e como fonte para os scripts de extração em `love-app/tools/`**.

**Nunca edite a versão HTML**, salvo quando o usuário pedir explicitamente para alterar a versão HTML.

## Mapa Rápido da Versão Ativa (`love-app/`)

- `love-app/conf.lua` e `love-app/main.lua` — bootstrap da engine LÖVE 11.5, loop principal e orquestração.
- `love-app/src/core/` — áudio, câmera, input, i18n, grid espacial, qualidade gráfica e QA.
- `love-app/src/state/` e `love-app/src/world/` — estado da partida (`world.lua`) e obstáculos de arena (`arenaObstacles.lua`).
- `love-app/src/entities/` e `love-app/src/systems/` — jogador, spawner, IA de minibosses, 4 chefes (`Vampire Lord`, `Abyssal Monolith`, `Supreme Reaper`, `Abyss Sovereign`), combate, hordas, armas, projéteis, progressão, pickups, eventos mundiais, cinemáticas de chefes e `devTools`.
- `love-app/src/render/` — motor vetorial (`vg.lua`), pós-processamento, 9 shaders GLSL, palco 3D do Altar (`render/altar/`), 5 heróis procedurais + skins (`render/heroes/`), renderizadores de chefes (`render/bosses/`), arenas/terreno/Altar de Sangue (`render/environment/`, `render/worldEvents/`), hordas, mortes e perigos.
- `love-app/src/ui/` — tema, widgets, ícones vetoriais, HUD de combate, telas de menu e meta-progressão (`charSelectScreen.lua`, `talentsScreen.lua`, `bestiaryScreen.lua`, `achievementsScreen.lua`) e modais.
- `love-app/assets/` — SFX `.wav`, dados `.json` e traduções i18n (`pt-BR`, `en`, `es`, `fr`), fontes `.ttf` e atlases `.png`.
- `love-app/packaging/` — scripts PowerShell de geração de ícones e empacotamento Windows/Android (`build_all.ps1`, `generate_icons.ps1`).
- `love-app/tools/` — scripts Node.js de extração de dados, baking de atlases e validação de paridade visual (`parity_manifest.json`).

## Execução e Build

- **Desktop:** `love-app/play.bat`
- **Mobile (390x844):** `love-app/play_mobile.bat`
- **Build Windows / Android:** `love-app/packaging/build_all.ps1`

## Artefatos Locais Ignorados pelo Git

Não tente versionar (nem assuma que faltam) as pastas locais de cache, build e QA ignoradas no `.gitignore`:
- `love-app/.chrome-*-tmp/`, `love-app/.tmp_chrome_baker/`
- `love-app/dist/`, `love-app/packaging/build/`, `love-app/packaging/tools/`, `love-app/packaging/generated/`, `love-app/packaging/keystore/`
- `love-app/qa_captures/`, `love-app/qa_compare/`, `love-app/qa_reference/`
