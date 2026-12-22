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

## Pipeline Obrigatório Pós-Modificação (Build + Commit + Push)

Sempre que aplicar alterações finais no código ou nos assets do jogo (dentro de `love-app/`), execute **obrigatoriamente** esta sequência antes de encerrar:

1. **Encerrar processos abertos:**
   ```powershell
   Get-Process -Name HordSlayer,love,lovec -ErrorAction SilentlyContinue | Stop-Process -Force
   ```
2. **Validação real em jogo (QA LÖVE):**
   Sempre que alterar UI, renderização, ícones/assets, áudio ou gameplay, capture e **inspecione visualmente** os screenshots relevantes (`1280x720` Desktop e `390x844` Mobile quando aplicável) usando `love-app\packaging\build\dev-runtime\lovec.exe` (fallback: `C:\src\love\lovec.exe`).
3. **Compilação obrigatória (`.exe` + `.apk`):**
   Execute sempre:
   ```powershell
   powershell -ExecutionPolicy Bypass -File "c:\Users\frans\Desktop\Hord Slayer\love-app\packaging\build_all.ps1"
   ```
   Confirme saída `0` e geração tanto do Windows `.exe` (`love-app/dist/windows/HordSlayer-win64/HordSlayer.exe`) quanto do Android `.apk` assinado (`love-app/dist/HordSlayer.apk`).
4. **Commit e Push automáticos:**
   Após validar e compilar com sucesso, adicione **explicitamente** apenas os arquivos modificados/criados da tarefa (nunca use `git add -A`/`git add .`, **nunca** versione `Hord.io.html` nem pastas ignoradas), crie commit(s) descritivo(s) em português no padrão Conventional Commits (`feat(...)`, `fix(...)`, `chore(...)`, `docs(...)`) e execute `git push origin main`.

> **Exceção de revisão/proposta:** Quando o usuário pedir apenas análise, crítica, plano ou pranchas/opções visuais antes da aprovação, **não** edite `love-app/`, **não** compile, **não** faça commit nem push até receber aprovação explícita.

### Ambiente de Shell
- Windows PowerShell 5.1: use `;` (nunca `&&` ou `||`) e verifique `$LASTEXITCODE`.

## Padrão Obrigatório de Revisão de Telas, UI & Game Design

Sempre que o usuário pedir para **revisar, auditar, criticar, polir ou redesenhar** qualquer tela, modal, menu ou HUD de Hord Slayer, **ative e siga automaticamente** a skill [ui-screen-review](.agents/skills/ui-screen-review/SKILL.md) e cubra **todos os 7 pilares** sem que o usuário precise repeti-los:

1. **Game Design & UX:** hierarquia de decisão, clareza de progressão/recompensa, redução de fricção, fluxo mouse/teclado/touch e ergonomia de polegar no mobile.
2. **Layout, Proporções & Responsividade:** Desktop (`1280x720`) e Mobile (`390x844`), respiro, alinhamento, zero corte/sobreposição de texto e distinção clara entre dados passivos e botões clicáveis.
3. **Direção de Arte Neo-Arcana & Anti-"Cara de IA":** coerência com as telas já redesenhadas (`charSelectScreen.lua`, `bestiaryScreen.lua`, `levelUpModal.lua` e o atlas autoral de ícones); evitar visual genérico/sintético (sem halos radiais excessivos, sem contornos grossos estilo sticker, sem gradientes plásticos e sem molduras repetitivas).
4. **Tipografia, Contraste & Localização (i18n):** reutilizar `theme.lua` (`utf8Upper`, `drawChamferRect`, fontes carregadas), garantir contraste legível em fundos escuros e sincronizar os **4 idiomas** (`pt-BR`, `en`, `es`, `fr`) em `love-app/assets/data/i18n_*.json`.
5. **Microinterações, Controles & Áudio:** estados hover/focus/active, transições suaves, atalhos visíveis e SFX coerentes via `love-app/src/core/audio.lua`.
6. **Desempenho LÖVE 11.5:** evitar alocações por frame, pré-compilar gradientes (`vg.compileStops`) e preservar FPS alto e estável.
7. **Validação Visual Real (Antes × Depois):** capturar e inspecionar screenshots reais no LÖVE antes de opinar e depois de implementar.

## Mapa Rápido da Versão Ativa (`love-app/`)

- `love-app/conf.lua` e `love-app/main.lua` — bootstrap da engine LÖVE 11.5, loop principal e orquestração.
- `love-app/src/core/` — áudio (com hot-switch automático Windows via OpenAL Soft 1.25.2), câmera, input, i18n, grid espacial, qualidade gráfica e QA.
- `love-app/src/state/` e `love-app/src/world/` — estado da partida (`world.lua`) e obstáculos de arena (`arenaObstacles.lua`).
- `love-app/src/entities/` e `love-app/src/systems/` — jogador, spawner, IA de minibosses, 4 chefes (`Vampire Lord`, `Abyssal Monolith`, `Supreme Reaper`, `Abyss Sovereign`), combate, hordas, armas, projéteis, progressão, pickups, eventos mundiais, cinemáticas de chefes e `devTools`.
- `love-app/src/render/` — motor vetorial (`vg.lua`), pós-processamento, 9 shaders GLSL, palco 3D do Altar (`render/altar/`), 5 heróis procedurais + skins (`render/heroes/`), renderizadores de chefes (`render/bosses/`), arenas/terreno/Altar de Sangue (`render/environment/`, `render/worldEvents/`), hordas, mortes e perigos.
- `love-app/src/ui/` — tema, widgets, ícones vetoriais/atlas (`icons.lua`, `vectorIcons.lua`), HUD de combate, telas de menu e meta-progressão (`charSelectScreen.lua`, `talentsScreen.lua`, `bestiaryScreen.lua`, `achievementsScreen.lua`) e modais (`levelUpModal.lua`, `chestModal.lua`, `pauseModal.lua`, `gameOverModal.lua`, `victoryModal.lua`).
- `love-app/assets/` — SFX `.wav`, dados `.json`, traduções i18n (`pt-BR`, `en`, `es`, `fr`), fontes `.ttf` e atlases `.png` (`card_icons.png`, `ui_icons.png`, `bestiary_hd/`).
- `love-app/packaging/` — scripts PowerShell de ícones e empacotamento Windows/Android (`build_all.ps1`, `generate_icons.ps1`).
- `love-app/tools/` — scripts Node.js de extração, baking de atlases (`bake_card_icons_hd.mjs`, `bake_bestiary_hd_atlas.mjs`) e QA (`parity_manifest.json`).

## Execução e Build

- **Desktop:** `love-app/play.bat` (usa `dev-runtime` com OpenAL Soft 1.25.2)
- **Mobile (390x844):** `love-app/play_mobile.bat`
- **Build Windows / Android:** `love-app/packaging/build_all.ps1`

## Artefatos Locais Ignorados pelo Git

Não tente versionar (nem assuma que faltam) as pastas locais de cache, build e QA ignoradas no `.gitignore`:
- `love-app/.chrome-*-tmp/`, `love-app/.tmp_chrome_baker/`, `love-app/.tmp_chrome_*/`
- `love-app/dist/`, `love-app/packaging/build/`, `love-app/packaging/tools/`, `love-app/packaging/generated/`, `love-app/packaging/keystore/`
- `love-app/qa_captures/`, `love-app/qa_compare/`, `love-app/qa_reference/`
