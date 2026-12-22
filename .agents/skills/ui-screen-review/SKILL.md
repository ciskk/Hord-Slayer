---
name: ui-screen-review
description: >-
  Use this skill whenever the user asks to review, audit, critique, polish, or
  redesign any screen, modal, HUD, or menu of Hord Slayer (love-app), such as
  Altar de Heróis, Astrolábio/Talentos, Bestiário, Conquistas, HUD, Level Up,
  Baú, Pausa, Game Over, or Vitória.
---

# Revisão de Telas, UI & Game Design — Hord Slayer (`love-app/`)

Siga este roteiro completo automaticamente sempre que o usuário pedir para revisar, criticar, melhorar ou redesenhar uma tela do jogo, sem exigir que ele repita critérios de game design, layout, responsividade ou validação.

## Passo 1 — Capturar e Inspecionar o Estado Atual (Antes de Opinar)

1. Escolha o(s) cenário(s) QA correspondentes na tabela abaixo.
2. Execute a captura real no LÖVE 11.5 (Desktop `1280x720` e Mobile `390x844` quando aplicável):
   ```powershell
   Set-Location "c:\Users\frans\Desktop\Hord Slayer\love-app"
   $lovec = "packaging\build\dev-runtime\lovec.exe"
   if (-not (Test-Path $lovec)) { $lovec = "C:\src\love\lovec.exe" }
   & $lovec "." --qa=<CENARIO> --res=1280x720 --out=qa_captures/ui_review
   ```
   *(Para cenários mobile, use `--res=390x844`.)*
3. **Inspecione visualmente todas as imagens geradas** com `read_file` antes de propor qualquer mudança.

### Tabela de Referência: Telas ↔ Arquivos Lua ↔ Cenários QA

| Tela / Modal | Arquivos Principais (`love-app/src/ui/`) | Cenários QA (`src/core/qa.lua`) |
| :--- | :--- | :--- |
| **Altar de Heróis** | `screens/charSelectScreen.lua`, `screens/charSelectWidgets.lua`, `render/altar/` | `v1_altar_roland_idle`, `v1_altar_ignis_attack`, `v1_altar_kael_power`, `v1_altar_kragdor_idle`, `v1_altar_valeria_attack`, `v1_altar_locked_modal`, `v1_altar_mobile` (`390x844`) |
| **Astrolábio / Talentos** | `screens/talentsScreen.lua` | `v1_astrolabe_forge`, `v1_astrolabe_blessings` |
| **Bestiário das Trevas** | `screens/bestiaryScreen.lua`, `screens/codexWidgets.lua` | `v1_bestiary_discovered`, `v1_bestiary_locked` *(aceita `--qa-creature=<ID>`)* |
| **Conquistas / Monumento** | `screens/achievementsScreen.lua`, `screens/codexWidgets.lua` | `v1_achievements_all`, `v1_journey_monument` |
| **HUD de Combate** | `hud.lua`, `render/ultButtonRenderer.lua` | `v1_gameplay_horde_desktop`, `v1_gameplay_desert_miniboss`, `v1_gameplay_highlands_pickups`, `v1_gameplay_blood_altar`, `v1_gameplay_mobile` (`390x844`) |
| **Level Up / Tarô** | `modals/levelUpModal.lua`, `modals/modalWidgets.lua`, `upgradePresentation.lua` | `v1_modal_levelup_desktop`, `v1_modal_levelup_mobile` (`390x844`) |
| **Baú / Recompensas** | `modals/chestModal.lua`, `modals/modalWidgets.lua` | `v1_modal_chest`, `v1_modal_chest_miniboss`, `v1_modal_chest_altar`, `v1_modal_chest_mobile` (`390x844`) |
| **Pausa / Ajustes** | `modals/pauseModal.lua`, `modals/modalWidgets.lua` | `v1_modal_pause_desktop`, `v1_modal_pause_mobile` (`390x844`) |
| **Game Over** | `modals/gameOverModal.lua`, `modals/modalWidgets.lua` | `v1_modal_gameover`, `v1_modal_gameover_zombie` |
| **Vitória** | `modals/victoryModal.lua`, `modals/modalWidgets.lua` | `v1_modal_victory` |

## Passo 2 — Leitura Técnica do Código e Textos

Leia em paralelo:
- O arquivo principal da tela/modal e seus widgets compartilhados.
- `love-app/src/ui/theme.lua`, `love-app/src/ui/icons.lua` e `love-app/src/ui/vectorIcons.lua` (para reutilizar tokens, fontes, `utf8Upper`, `drawChamferRect` e ícones existentes).
- `love-app/assets/data/i18n_pt-BR.json` (e ao alterar textos/chaves, mantenha sincronizados `i18n_en.json`, `i18n_es.json` e `i18n_fr.json`).

## Passo 3 — Auditoria Completa nos 7 Pilares

Avalie rigorosamente cada um destes pontos:

1. **Game Design & UX**
   - A ação principal e a decisão mais importante saltam aos olhos em menos de 1 segundo?
   - Há clareza imediata sobre custo, recompensa, requisito, progresso e estado (bloqueado/descoberto/pronto/máx)?
   - Há fricção desnecessária (cliques extras, informações espalhadas, modais excessivos, texto prolixo)?
   - A navegação funciona bem com mouse, teclado (`ESC`, `TAB`, setas, atalhos) e touch (zona do polegar no mobile `390x844`)?

2. **Layout, Proporções & Responsividade**
   - Testar mentalmente e visualmente em `1280x720` (Desktop) e `390x844` (Mobile portrait).
   - Zero sobreposição, zero clipping, zero texto truncado sem necessidade, zero área morta sem propósito.
   - Dados passivos (saldos, contadores, métricas) devem se diferenciar visualmente de botões clicáveis (evitar bordas de botão em dados estáticos).

3. **Direção de Arte Neo-Arcana & Anti-"Cara de IA"**
   - Manter coesão com as telas referência já redesenhadas (`charSelectScreen.lua`, `bestiaryScreen.lua`, `levelUpModal.lua` e o atlas autoral `card_icons.png`).
   - Eliminar sinais genéricos/sintéticos: excesso de halos radiais moles, contornos grossos uniformes tipo sticker, gradientes plásticos, excesso de neon arco-íris e molduras/badges repetitivos.

4. **Tipografia, Contraste & Localização (i18n)**
   - Usar exclusivamente fontes e tamanhos pré-registrados em `theme.lua` e `theme.utf8Upper` para acentuação correta.
   - Garantir contraste forte entre título, subtítulo, label, valor numérico e fundo obsidiana/púrpura.
   - Nunca hardcodar strings visíveis; atualizar sempre os **4 idiomas** (`pt-BR`, `en`, `es`, `fr`).

5. **Microinterações, Controles & Áudio**
   - Hover, focus, estado ativo e disabled com feedback claro e imediato.
   - Transições suaves, scrollbars finas/visíveis quando há rolagem e SFX coerentes via `love-app/src/core/audio.lua`.

6. **Desempenho LÖVE 11.5**
   - Sem criação de tabelas/gradientes/fontes dentro do loop de draw por frame; usar `vg.compileStops`, cache/atlases e manter FPS saudável nas capturas QA.

7. **Consistência Arquitetural**
   - Manter escopo exclusivo em `love-app/`. Nunca editar a versão HTML5 legada da raiz.
   - Se alterar comportamento ou assets de `bestiary_hd/`, `card_icons.png` ou similares, atualizar o script baker correspondente em `love-app/tools/`.

## Passo 4 — Modo Crítica vs. Modo Implementação

- **Quando o usuário pedir apenas revisão / análise / sugestões:** apresente os achados priorizados em **`P0` (crítico/quebrado)**, **`P1` (alto impacto visual/UX)** e **`P2` (polimento)** com proposta concreta de redesign — **sem** editar `love-app/`, compilar, commitar ou dar push até aprovação.
- **Quando o usuário pedir para revisar e já aplicar (ou após aprovar a proposta):** implemente mantendo as alterações bem escopadas e siga para o Passo 5.

## Passo 5 — Validação Visual, Build, Commit e Push (Pós-Alteração)

1. Capture novamente os screenshots QA afetados (Desktop + Mobile) e **inspecione-os via `read_file`**, corrigindo qualquer desalinhamento, corte ou regressão.
2. Feche processos abertos (`HordSlayer`, `love`, `lovec`).
3. Execute a compilação completa (`.exe` + `.apk`):
   ```powershell
   powershell -ExecutionPolicy Bypass -File "c:\Users\frans\Desktop\Hord Slayer\love-app\packaging\build_all.ps1"
   ```
4. Faça `git add` explícito dos arquivos modificados/novos (nunca `Hord.io.html` nem pastas ignoradas), crie commit(s) descritivo(s) em português e execute `git push origin main`.
