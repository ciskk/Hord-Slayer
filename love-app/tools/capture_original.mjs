import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const LOVE_ROOT = path.resolve(__dirname, '..');
const ORIGINAL_ROOT = path.resolve(LOVE_ROOT, '..');
const OUT_DIR = path.join(LOVE_ROOT, 'qa_reference');
const MANIFEST_PATH = path.join(__dirname, 'parity_manifest.json');
const CHROME_PATH = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.wav': 'audio/wav',
  '.ttf': 'font/ttf',
  '.woff2': 'font/woff2'
};

const ALL_ACHIEVEMENTS = [
  'hero_ignis', 'hero_kael', 'hero_kragdor', 'hero_valeria', 'all_heroes_unlocked',
  'first_blood', 'kills_10k', 'kills_25k', 'single_run_kills_2k',
  'survive_10m', 'survive_15m', 'boss_vampire', 'boss_monolith', 'boss_reaper',
  'abyss_conqueror', 'all_bosses_slain', 'wave_5_reached', 'first_evolution',
  'evolutions_10', 'max_weapons_evolved', 'chests_opened_15', 'bestiary_15',
  'bestiary_35', 'reach_level_30', 'score_100k'
];

const MOCK_BEST_RUN = {
  heroKey: 'KNIGHT',
  heroName: 'Sir Roland',
  heroTitle: 'O Paladino',
  seconds: 742,
  time: '12:22',
  timeStr: '12:22',
  kills: 2640,
  level: 28,
  wave: 10,
  highestWave: 10,
  souls: 1840,
  weapons: [
    { type: 'HAMMER', name: 'Martelo Sagrado', level: 4, evolved: true, iconKey: 'hammer' },
    { type: 'AURA', name: 'Aura Sagrada', level: 5, evolved: true, iconKey: 'aura' },
    { type: 'ORBITALS', name: 'Bíblias Orbitais', level: 3, evolved: true, iconKey: 'orbitals' }
  ],
  passives: [
    'Poder Bruto (+45%)',
    'Armadura Rúnica (+90 HP)',
    'Asas do Vento (+4.1 Vel)'
  ],
  bossesDefeatedCount: 4,
  isVictory: true,
  score: 184250,
  date: '14/12/2026'
};

fs.mkdirSync(OUT_DIR, { recursive: true });

function parseCliArgs() {
  const args = process.argv.slice(2);
  let filter = null;
  let only = null;
  let includeLegacy = false;
  for (const arg of args) {
    if (arg.startsWith('--filter=')) filter = arg.slice('--filter='.length).toLowerCase();
    else if (arg.startsWith('--only=')) only = new Set(arg.slice('--only='.length).split(',').map((s) => s.trim()).filter(Boolean));
    else if (arg === '--legacy') includeLegacy = true;
  }
  return { filter, only, includeLegacy };
}

function startStaticServer() {
  return new Promise((resolve) => {
    const server = http.createServer((req, res) => {
      const url = new URL(req.url, 'http://127.0.0.1');
      let pathname = decodeURIComponent(url.pathname);
      if (pathname === '/__seed') {
        res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
        res.end('<!doctype html><html><head><meta charset="utf-8"></head><body>seed</body></html>');
        return;
      }
      if (pathname === '/') pathname = '/index.html';
      const filePath = path.resolve(ORIGINAL_ROOT, '.' + pathname);
      if (!filePath.startsWith(ORIGINAL_ROOT) || !fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
        res.writeHead(404);
        res.end('Not found');
        return;
      }
      const ext = path.extname(filePath).toLowerCase();
      res.writeHead(200, { 'Content-Type': MIME_TYPES[ext] || 'application/octet-stream' });
      fs.createReadStream(filePath).pipe(res);
    });
    server.listen(0, '127.0.0.1', () => {
      resolve({ server, port: server.address().port });
    });
  });
}

class CDPClient {
  constructor(wsUrl) {
    this.ws = new WebSocket(wsUrl);
    this.nextId = 1;
    this.pending = new Map();
    this.ready = new Promise((resolve, reject) => {
      this.ws.addEventListener('open', resolve, { once: true });
      this.ws.addEventListener('error', reject, { once: true });
    });
    this.ws.addEventListener('message', (evt) => {
      const msg = JSON.parse(evt.data);
      if (msg.id && this.pending.has(msg.id)) {
        const { resolve, reject } = this.pending.get(msg.id);
        this.pending.delete(msg.id);
        if (msg.error) reject(new Error(msg.error.message || JSON.stringify(msg.error)));
        else resolve(msg.result);
      }
    });
  }

  async send(method, params = {}) {
    await this.ready;
    const id = this.nextId++;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject });
      this.ws.send(JSON.stringify({ id, method, params }));
    });
  }

  close() {
    try { this.ws.close(); } catch (_) {}
  }
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function evalJS(cdp, expression) {
  const res = await cdp.send('Runtime.evaluate', {
    expression,
    awaitPromise: true,
    returnByValue: true
  });
  if (res.exceptionDetails) {
    const desc = res.exceptionDetails.exception?.description || res.exceptionDetails.text || 'Runtime.evaluate error';
    throw new Error(desc);
  }
  return res.result?.value;
}

function buildSeedForScenario(id) {
  const base = {
    hord_language: 'pt-BR',
    hord_persistent_gold_v1: '0',
    hord_meta_tree_v1: '{}',
    hord_achievements_v2: '[]',
    hord_bestiary_v1: '{}',
    hord_bestiary_seen_v1: '[]',
    hord_achievements_seen_v1: '[]',
    hord_hero_records_v2: '{}'
  };

  if (id === 'v1_altar_roland_idle') {
    base.hord_persistent_gold_v1 = '1250';
    base.hord_achievements_v2 = JSON.stringify(['hero_ignis', 'boss_vampire']);
    base.hord_bestiary_v1 = JSON.stringify({ ZOMBIE: 5 });
    base.hord_bestiary_seen_v1 = JSON.stringify(['ZOMBIE']);
    base.hord_achievements_seen_v1 = JSON.stringify(['hero_ignis', 'boss_vampire']);
  } else if (
    id === 'v1_altar_ignis_attack' ||
    id === 'v1_altar_kael_power' ||
    id === 'v1_altar_kragdor_idle' ||
    id === 'v1_altar_valeria_attack'
  ) {
    base.hord_persistent_gold_v1 = '2400';
    base.hord_achievements_v2 = JSON.stringify(ALL_ACHIEVEMENTS);
    base.hord_achievements_seen_v1 = JSON.stringify(ALL_ACHIEVEMENTS);
  } else if (id === 'v1_altar_locked_modal') {
    base.hord_persistent_gold_v1 = '800';
    base.hord_achievements_v2 = '[]';
  } else if (id === 'v1_altar_mobile') {
    base.hord_persistent_gold_v1 = '2400';
    base.hord_achievements_v2 = JSON.stringify(['hero_ignis', 'boss_vampire']);
    base.hord_achievements_seen_v1 = JSON.stringify(['hero_ignis', 'boss_vampire']);
  } else if (id === 'v1_astrolabe_forge' || id === 'v1_astrolabe_blessings') {
    base.hord_persistent_gold_v1 = '3200';
    base.hord_meta_tree_v1 = JSON.stringify({
      damage: 2, crit: 1, hp: 1, armor: 1, regen: 1, magnet: 1, gold: 1
    });
  } else if (id === 'v1_bestiary_discovered' || id === 'v1_bestiary_locked') {
    base.hord_bestiary_v1 = JSON.stringify({
      ZOMBIE: 14,
      STALKER: 5,
      BLOOD_GARGOYLE: 1,
      BOSS_1: 1,
      BOSS_2: 1
    });
    base.hord_bestiary_seen_v1 = JSON.stringify(['ZOMBIE', 'STALKER', 'BLOOD_GARGOYLE', 'BOSS_1', 'BOSS_2']);
  } else if (id === 'v1_achievements_all' || id === 'v1_journey_monument') {
    base.hord_persistent_gold_v1 = '5400';
    base.hord_achievements_v2 = JSON.stringify(ALL_ACHIEVEMENTS);
    base.hord_achievements_seen_v1 = JSON.stringify(ALL_ACHIEVEMENTS);
    base.hord_best_run_v1 = JSON.stringify(MOCK_BEST_RUN);
    base.hord_hero_records_v2 = JSON.stringify({
      KNIGHT: { runsPlayed: 4, victories: 2, maxKills: 2640, bestSeconds: 742, maxLevel: 28, highestWave: 10 }
    });
    base.hord_stats_v2 = JSON.stringify({
      totalKills: 28400, totalRuns: 12, totalWins: 4, totalTimeSeconds: 5120,
      bestTimeSeconds: 742, maxKillsInRun: 2640, highestWave: 10, highestLevel: 28,
      chestsOpened: 18, evolutionsCount: 12
    });
  }
  return base;
}

async function seedAndLoadPage(cdp, baseUrl, seedUrl, width, height, mobile, seedMap) {
  await cdp.send('Emulation.setDeviceMetricsOverride', {
    width,
    height,
    deviceScaleFactor: 1,
    mobile,
    screenWidth: width,
    screenHeight: height
  });

  await cdp.send('Page.navigate', { url: seedUrl });
  await sleep(120);
  await evalJS(cdp, `(() => {
    localStorage.clear();
    const data = ${JSON.stringify(seedMap)};
    for (const [k, v] of Object.entries(data)) localStorage.setItem(k, v);
  })()`);

  await cdp.send('Page.navigate', { url: baseUrl });
  for (let i = 0; i < 45; i++) {
    const ready = await evalJS(cdp, `(() => {
      const btn = document.getElementById('confirm-hero-btn');
      return !!(btn && document.fonts && document.fonts.status === 'loaded');
    })()`);
    if (ready) break;
    await sleep(150);
  }
  await sleep(450);
}

function getScenarioSetupJS(id) {
  const wrapAsync = (body) => `(async () => {\n${body}\n})()`;
  const startMatchHelper = `
    async function startCleanMatch(heroKey, theme) {
      const playerMod = await import('/src/entities/player.js');
      const charMod = await import('/src/ui/modals/characterSelectModal.js');
      const mainMod = await import('/src/main.js');
      const gsMod = await import('/src/state/gameState.js');
      const colMod = await import('/src/state/collections.js');
      const envMod = await import('/src/render/environment.js');
      const devMod = await import('/src/systems/devtools.js');
      const hudMod = await import('/src/ui/hudController.js');
      const wavesMod = await import('/src/systems/waves.js');

      playerMod.setSelectedHeroKey(heroKey);
      charMod.closeCharSelectModal();
      mainMod.resetGame();
      gsMod.endMatchIntro();
      gsMod.cinematicCamera.isCinematic = false;
      gsMod.cinematicCamera.letterboxProgress = 0;
      gsMod.resetCameraZoom();

      const hudEl = document.getElementById('hud');
      if (hudEl) hudEl.classList.remove('hud-cinematic-intro', 'hud-hidden', 'hud-cinematic-death');
      const skillBtn = document.getElementById('skill-btn-container');
      if (skillBtn) skillBtn.classList.remove('hud-cinematic-intro', 'hud-hidden', 'hud-cinematic-death');
      const waveCard = document.getElementById('hud-wave-card');
      if (waveCard) waveCard.classList.remove('banner-suppressed');

      colMod.enemies.length = 0;
      colMod.gems.length = 0;
      colMod.chests.length = 0;
      colMod.drops.length = 0;
      colMod.acidPuddles.length = 0;
      colMod.bullets.length = 0;
      colMod.enemyBullets.length = 0;
      colMod.bossTelegraphs.length = 0;
      colMod.bossProjectiles.length = 0;
      colMod.bossShockwaves.length = 0;

      devMod.devCheats.godMode = true;
      playerMod.player.iFrames = 999999;

      if (theme) {
        envMod.transitionToArenaTheme(theme, 30);
        for (let k = 0; k < 7; k++) {
          gsMod.advanceFrameCount(6);
          envMod.renderEnvironment(gsMod.ctx);
        }
      }
      function finishBiomeTransition() {
        for (let k = 0; k < 28; k++) {
          gsMod.advanceFrameCount(6);
          envMod.renderEnvironment(gsMod.ctx);
        }
      }
      function clearWaveBanner() {
        const seconds = Math.floor(gsMod.frameCount / 60);
        const w = wavesMod.getCurrentWave(wavesMod.getEffectiveHordeSeconds(seconds));
        if (w) gsMod.setLastAnnouncedWaveIndex(w.index);
        gsMod.waveAnnouncement.timer = 0;
      }
      clearWaveBanner();
      hudMod.applyHeroVisuals();
      function syncHud() {
        clearWaveBanner();
        const seconds = Math.floor(gsMod.frameCount / 60);
        const currentWave = wavesMod.getCurrentWave(wavesMod.getEffectiveHordeSeconds(seconds));
        hudMod.updateHUD(1, {
          gameState: gsMod.gameState,
          activeBoss: colMod.activeBoss,
          currentArenaTheme: gsMod.currentArenaTheme,
          seconds,
          currentWave
        });
      }
      syncHud();
      return { playerMod, charMod, mainMod, gsMod, colMod, envMod, devMod, hudMod, wavesMod, syncHud, clearWaveBanner, finishBiomeTransition };
    }
  `;

  switch (id) {
    case 'v1_altar_roland_idle':
      return `(async () => {
        const el = document.querySelector('[data-hero="KNIGHT"]');
        if (el) el.click();
      })()`;

    case 'v1_altar_ignis_attack':
      return `(async () => {
        const charMod = await import('/src/ui/modals/characterSelectModal.js');
        const el = document.querySelector('[data-hero="MAGE"]');
        if (el) el.click();
        await new Promise(r => setTimeout(r, 650));
        const pBtn = document.querySelector('.stage-pose-btn[data-pose="combat"]');
        if (pBtn) pBtn.click();
        const prevMod = await import('/src/render/characterPreview.js');
        prevMod.triggerHeroAttack(true);
      })()`;

    case 'v1_altar_kael_power':
      return `(async () => {
        const el = document.querySelector('[data-hero="ROGUE"]');
        if (el) el.click();
        await new Promise(r => setTimeout(r, 650));
        const pBtn = document.querySelector('.stage-pose-btn[data-pose="skill"]');
        if (pBtn) pBtn.click();
      })()`;

    case 'v1_altar_kragdor_idle':
      return `(async () => {
        const el = document.querySelector('[data-hero="BARBARIAN"]');
        if (el) el.click();
        await new Promise(r => setTimeout(r, 650));
      })()`;

    case 'v1_altar_valeria_attack':
      return `(async () => {
        const el = document.querySelector('[data-hero="ALCHEMIST"]');
        if (el) el.click();
        await new Promise(r => setTimeout(r, 650));
        const pBtn = document.querySelector('.stage-pose-btn[data-pose="combat"]');
        if (pBtn) pBtn.click();
        const prevMod = await import('/src/render/characterPreview.js');
        prevMod.triggerHeroAttack(true);
      })()`;

    case 'v1_altar_locked_modal':
      return `(async () => {
        const charMod = await import('/src/ui/modals/characterSelectModal.js');
        charMod.openLockedHeroModal('MAGE');
      })()`;

    case 'v1_altar_mobile':
      return `(async () => {
        const charMod = await import('/src/ui/modals/characterSelectModal.js');
        const el = document.querySelector('[data-hero="MAGE"]');
        if (el) el.click();
        await new Promise(r => setTimeout(r, 650));
        charMod.setBottomSheetState('half', false);
      })()`;

    case 'v1_astrolabe_forge':
      return `(async () => {
        const talMod = await import('/src/ui/modals/talentsModal.js');
        talMod.openTalentsModal();
        talMod.selectAstrolabeNode('phoenix', false);
      })()`;

    case 'v1_astrolabe_blessings':
      return `(async () => {
        const talMod = await import('/src/ui/modals/talentsModal.js');
        talMod.openTalentsModal();
        talMod.switchPillarMode('blessings');
      })()`;

    case 'v1_bestiary_discovered':
      return `(async () => {
        const bestMod = await import('/src/ui/modals/bestiaryModal.js');
        bestMod.openBestiaryModal();
        bestMod.selectBestiaryCreature('BOSS_1');
      })()`;

    case 'v1_bestiary_locked':
      return `(async () => {
        const bestMod = await import('/src/ui/modals/bestiaryModal.js');
        bestMod.openBestiaryModal();
        bestMod.selectBestiaryCreature('BOSS_4');
      })()`;

    case 'v1_achievements_all':
      return `(async () => {
        const achMod = await import('/src/ui/modals/achievementsModal.js');
        achMod.openAchievementsModal();
        const allTab = document.querySelector('.achievements-tab-btn[data-cat="ALL"]');
        if (allTab) allTab.click();
      })()`;

    case 'v1_journey_monument':
      return `(async () => {
        const achMod = await import('/src/ui/modals/achievementsModal.js');
        achMod.openAchievementsModal();
      })()`;

    case 'v1_gameplay_horde_desktop':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, syncHud } = await startCleanMatch('KNIGHT', 'CEMETERY');
        const spawnerMod = await import('/src/entities/enemies/spawner.js');
        const pickupsMod = await import('/src/systems/pickups.js');
        const p = playerMod.player;
        p.auraLvl = 2; p.orbitals = 2; p.damageMult = 1.15;
        const types = ['ZOMBIE', 'BAT', 'SHIELDED', 'GOLEM', 'SHOOTER', 'NECRO', 'STALKER', 'TRAIL_CRAWLER', 'CRYPT_WEAVER'];
        for (let i = 0; i < 64; i++) {
          const ang = (i / 64) * Math.PI * 2 + (i % 5) * 0.14;
          const dist = 105 + (i % 7) * 40;
          const e = spawnerMod.createEnemy(types[i % types.length], p.x + Math.cos(ang) * dist, p.y + Math.sin(ang) * dist, i % 14 === 0);
          if (i % 9 === 0) e.hitFlash = 6;
          e.emergeTimer = 0;
          colMod.enemies.push(e);
          if (i % 6 === 0) pickupsMod.spawnOrMergeGem(colMod.gems, e.x + 12, e.y - 8, i % 15 === 0 ? 15 : 4);
        }
        const ch = { x: p.x + 150, y: p.y - 95, z: 0, vz: 0, gravity: 0.32, bounce: 0.52, radius: 18, tier: 'BOSS', isResting: true, sparkleTimer: 0, pulseOffset: 0.5 };
        colMod.chests.push(ch);
        gsMod.setFrameCount(34 * 60);
        gsMod.gameState.kills = 48;
        syncHud();
      })()`;

    case 'v1_gameplay_desert_miniboss':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, syncHud } = await startCleanMatch('MAGE', 'DESERT');
        const spawnerMod = await import('/src/entities/enemies/spawner.js');
        const p = playerMod.player;
        gsMod.gameState.isPaused = true;
        const m1 = spawnerMod.createEnemy('CHAOS_HERALD', p.x + 175, p.y - 65, false);
        const m2 = spawnerMod.createEnemy('SEISMIC_SMASHER', p.x - 185, p.y - 45, false);
        const m3 = spawnerMod.createEnemy('VOID_PRECURSOR', p.x + 25, p.y + 165, false);
        m1.emergeTimer = 0; m2.emergeTimer = 0; m3.emergeTimer = 0;
        colMod.enemies.push(m1, m2, m3);
        for (let i = 0; i < 30; i++) {
          const ang = (i / 30) * Math.PI * 2;
          const e = spawnerMod.createEnemy(i % 2 === 0 ? 'BASALT_GARGOYLE' : 'RUNE_SCRIBE', p.x + Math.cos(ang) * 235, p.y + Math.sin(ang) * 190, false);
          e.emergeTimer = 0;
          colMod.enemies.push(e);
        }
        gsMod.setFrameCount(142 * 60);
        gsMod.gameState.kills = 214;
        syncHud();
      })()`;

    case 'v1_gameplay_highlands_pickups':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, syncHud } = await startCleanMatch('ALCHEMIST', 'HIGHLANDS');
        const spawnerMod = await import('/src/entities/enemies/spawner.js');
        const pickupsMod = await import('/src/systems/pickups.js');
        const p = playerMod.player;
        gsMod.gameState.isPaused = true;
        p.orbitals = 2; p.auraLvl = 3;
        const pool = ['DULLAHAN_VANGUARD', 'MAIDEN_THORNS', 'MIRROR_BANSHEE', 'CHAIN_FLAYER', 'FORGE_PYREGUARD', 'GRAVE_GORGON'];
        for (let i = 0; i < 36; i++) {
          const ang = (i / 36) * Math.PI * 2;
          const dist = 135 + (i % 4) * 44;
          const e = spawnerMod.createEnemy(pool[i % pool.length], p.x + Math.cos(ang) * dist, p.y + Math.sin(ang) * dist, i % 10 === 0);
          e.emergeTimer = 0;
          colMod.enemies.push(e);
        }
        colMod.acidPuddles.push(
          { x: p.x - 95, y: p.y + 40, radius: 42, life: 180, maxLife: 220, isAlchemist: true, isEvolved: true, damage: 15 },
          { x: p.x + 115, y: p.y + 55, radius: 36, life: 160, maxLife: 220, isAlchemist: true, isEvolved: false, damage: 12 },
          { x: p.x - 30, y: p.y - 110, radius: 38, life: 170, maxLife: 220, isFire: true, isIgnisStep: true, damage: 14 }
        );
        pickupsMod.spawnOrMergeGem(colMod.gems, p.x - 55, p.y - 35, 2);
        pickupsMod.spawnOrMergeGem(colMod.gems, p.x - 25, p.y - 45, 4);
        pickupsMod.spawnOrMergeGem(colMod.gems, p.x + 15, p.y - 45, 15);
        pickupsMod.spawnOrMergeGem(colMod.gems, p.x + 55, p.y - 40, 80, true);
        colMod.drops.push(
          { x: p.x - 75, y: p.y + 90, type: 'HEART', radius: 8, life: 1200 },
          { x: p.x, y: p.y + 95, type: 'MAGNET', radius: 8, life: 1200 },
          { x: p.x + 75, y: p.y + 90, type: 'CLOCK', radius: 8, life: 1200 }
        );
        colMod.chests.push(
          { x: p.x - 140, y: p.y - 75, z: 0, vz: 0, gravity: 0.32, bounce: 0.52, radius: 18, tier: 'BOSS', isResting: true, sparkleTimer: 0, pulseOffset: 0.2 },
          { x: p.x + 160, y: p.y - 65, z: 0, vz: 0, gravity: 0.32, bounce: 0.52, radius: 15, tier: 'MINI_BOSS', isResting: true, sparkleTimer: 0, pulseOffset: 1.4 }
        );
        gsMod.setFrameCount(230 * 60);
        gsMod.gameState.kills = 412;
        syncHud();
      })()`;

    case 'v1_gameplay_blood_altar':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, syncHud } = await startCleanMatch('KNIGHT', 'CEMETERY');
        const spawnerMod = await import('/src/entities/enemies/spawner.js');
        const weMod = await import('/src/systems/worldEvents.js');
        const p = playerMod.player;
        gsMod.gameState.isPaused = true;
        p.auraLvl = 2;
        weMod.spawnBloodAltar(p, 0, 95);
        const altar = weMod.getActiveBloodAltar();
        if (altar) {
          altar.state = 'ACTIVE';
          altar.timer = 6.4;
          altar.maxTimer = 10.0;
          altar.outOfCircleGrace = 1.5;
        }
        for (let i = 0; i < 45; i++) {
          const ang = (i / 45) * Math.PI * 2;
          const d = 155 + (i % 5) * 40;
          const e = spawnerMod.createEnemy(i % 3 === 0 ? 'SHIELDED' : 'ZOMBIE', (altar ? altar.x : p.x) + Math.cos(ang) * d, (altar ? altar.y : p.y) + Math.sin(ang) * d, false);
          e.emergeTimer = 0;
          colMod.enemies.push(e);
        }
        weMod.updateBloodAltarHUD(altar);
        gsMod.setFrameCount(104 * 60);
        gsMod.gameState.kills = 162;
        syncHud();
      })()`;

    case 'v1_gameplay_mobile':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, syncHud } = await startCleanMatch('ALCHEMIST', 'SANCTUARY');
        const spawnerMod = await import('/src/entities/enemies/spawner.js');
        const pickupsMod = await import('/src/systems/pickups.js');
        const p = playerMod.player;
        gsMod.gameState.isPaused = true;
        p.orbitals = 2;
        for (let i = 0; i < 36; i++) {
          const ang = (i / 36) * Math.PI * 2;
          const dist = 115 + (i % 4) * 42;
          const e = spawnerMod.createEnemy(i % 3 === 0 ? 'PLAGUE_APOTHECARY' : 'TOLL_BELLRINGER', p.x + Math.cos(ang) * dist, p.y + Math.sin(ang) * dist, false);
          e.emergeTimer = 0;
          colMod.enemies.push(e);
        }
        colMod.chests.push({ x: p.x + 85, y: p.y - 120, z: 0, vz: 0, gravity: 0.32, bounce: 0.52, radius: 18, tier: 'BOSS', isResting: true, sparkleTimer: 0, pulseOffset: 0.4 });
        pickupsMod.spawnOrMergeGem(colMod.gems, p.x - 45, p.y + 45, 15);
        gsMod.setFrameCount(195 * 60);
        gsMod.gameState.kills = 310;
        syncHud();
      })()`;

    case 'v1_boss1_intro':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, syncHud, clearWaveBanner, finishBiomeTransition } = await startCleanMatch('KNIGHT', 'VAMPIRE');
        const bossSelectMod = await import('/src/ui/modals/bossSelectModal.js');
        bossSelectMod.launchBossTest(1, 0);
        gsMod.gameState.isPaused = true;
        finishBiomeTransition();
        clearWaveBanner();
        const p = playerMod.player;
        const b = colMod.activeBoss;
        if (b) {
          b.x = p.x + 150; b.y = p.y - 45; b.facing = -1;
          b.actionState = 'SPAWN_INTRO';
          b.introTimer = 110;
          b.hasTriggeredTitle = true;
          b.titleTimer = 140;
          b.titleMaxTimer = 180;
        }
        p.iFrames = 999999;
        syncHud();
        await new Promise(r => setTimeout(r, 150));
      })()`;

    case 'v1_boss1_combat':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, syncHud, clearWaveBanner, finishBiomeTransition } = await startCleanMatch('KNIGHT', 'VAMPIRE');
        const bossSelectMod = await import('/src/ui/modals/bossSelectModal.js');
        const barksMod = await import('/src/systems/barks.js');
        const p = playerMod.player;
        p.auraLvl = 3; p.orbitals = 2;
        bossSelectMod.launchBossTest(1, 0);
        gsMod.gameState.isPaused = true;
        finishBiomeTransition();
        gsMod.endMatchIntro();
        gsMod.cinematicCamera.isCinematic = false;
        gsMod.cinematicCamera.letterboxProgress = 0;
        gsMod.resetCameraZoom();
        clearWaveBanner();
        const b = colMod.activeBoss;
        if (b) {
          b.actionState = 'CHASE'; b.isTargetable = true;
          b.isEnraged = true; b.hasEnraged = true;
          b.hp = Math.floor(b.maxHp * 0.36);
          b.x = p.x + 150; b.y = p.y - 35; b.facing = -1;
          b.titleTimer = 0;
          colMod.bossTelegraphs.push(
            { type: 'SCYTHE_CLEAVE', x: b.x, y: b.y, angle: Math.PI * 0.9, radius: 155, arcHalf: Math.PI * 0.38, timer: 40, maxTimer: 60, damage: 45, color: '#ff4757', colorRgb: '255, 71, 87' },
            { type: 'MIST_DASH_LANE', x: b.x, y: b.y + 45, angle: Math.PI, length: 280, width: 68, timer: 22, maxTimer: 40 }
          );
          barksMod.triggerBossBark(1, 'ENRAGE');
        }
        p.iFrames = 999999;
        syncHud();
      })()`;

    case 'v1_boss2_monolith':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, syncHud, clearWaveBanner, finishBiomeTransition } = await startCleanMatch('ALCHEMIST', 'MONOLITH');
        const bossSelectMod = await import('/src/ui/modals/bossSelectModal.js');
        const p = playerMod.player;
        p.orbitals = 2;
        bossSelectMod.launchBossTest(2, 0);
        gsMod.gameState.isPaused = true;
        finishBiomeTransition();
        gsMod.endMatchIntro();
        gsMod.cinematicCamera.isCinematic = false;
        gsMod.cinematicCamera.letterboxProgress = 0;
        gsMod.resetCameraZoom();
        clearWaveBanner();
        const b = colMod.activeBoss;
        if (b) {
          b.actionState = 'PROPAGATING_SURGE'; b.actionTimer = 32; b.surgeMaxTimer = 49;
          b.isTargetable = true; b.hasTransitionedP2 = true; b.phase = 2; b.isEnraged = true;
          b.hp = Math.floor(b.maxHp * 0.48);
          b.x = p.x + 160; b.y = p.y - 20; b.facing = -1;
          b.titleTimer = 0;
          if (b.orbitals) b.orbitals.forEach(o => { o.isTargetable = true; });
          if (b.thermalVents) b.thermalVents.push({ x: p.x - 120, y: p.y + 70, radius: 32, life: 500, maxLife: 660 });
          colMod.bossTelegraphs.push(
            { type: 'FALLING_ROCK', x: p.x - 95, y: p.y - 80, radius: 44, timer: 16, maxTimer: 52, damage: 65 },
            { type: 'FISSURE_NODE', x: p.x - 45, y: p.y + 100, originX: b.x, originY: b.y, radius: 30, timer: 22, maxTimer: 52, damage: 57 }
          );
        }
        p.iFrames = 999999;
        syncHud();
      })()`;

    case 'v1_boss3_reaper':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, syncHud, clearWaveBanner, finishBiomeTransition } = await startCleanMatch('ROGUE', 'REAPER');
        const bossSelectMod = await import('/src/ui/modals/bossSelectModal.js');
        const p = playerMod.player;
        p.evolvedSword = true; p.orbitals = 3;
        bossSelectMod.launchBossTest(3, 0);
        gsMod.gameState.isPaused = true;
        finishBiomeTransition();
        gsMod.endMatchIntro();
        gsMod.cinematicCamera.isCinematic = false;
        gsMod.cinematicCamera.letterboxProgress = 0;
        gsMod.resetCameraZoom();
        clearWaveBanner();
        const b = colMod.activeBoss;
        if (b) {
          b.actionState = 'DEATH_TOLL_ACTIVE'; b.isTargetable = true;
          b.hasEnraged = true; b.isEnraged = true; b.isPhase3 = true; b.hasDualScythes = true;
          b.hp = Math.floor(b.maxHp * 0.16);
          b.x = p.x + 165; b.y = p.y - 25; b.facing = -1;
          b.titleTimer = 0;
          if (b.lanterns) b.lanterns.forEach(l => { l.isTargetable = true; });
          b.deathToll = { chimesLeft: 1, nextChimeTimer: 40, rings: [{ x: b.x, y: b.y, r: 165, maxR: 680, safeOffset: 0.6 }] };
          if (b.soulWells) b.soulWells.push({ x: p.x - 90, y: p.y + 65, radius: 44, fuse: 25, maxFuse: 44, detonated: false });
          colMod.bossProjectiles.push({ type: 'SOUL_SCYTHE', x: p.x - 60, y: p.y - 90, vx: 3.5, vy: 2.0, radius: 20, damage: 55, life: 90, maxLife: 140, angle: 0.8 });
        }
        p.iFrames = 999999;
        syncHud();
      })()`;

    case 'v1_boss4_sovereign':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, syncHud, clearWaveBanner, finishBiomeTransition } = await startCleanMatch('MAGE', 'ABYSS');
        const bossSelectMod = await import('/src/ui/modals/bossSelectModal.js');
        const apMod = await import('/src/entities/bosses/abyssSovereign/arenaPatterns.js');
        const p = playerMod.player;
        p.evolvedStaff = true; p.orbitals = 2;
        bossSelectMod.launchBossTest(4, 0);
        gsMod.gameState.isPaused = true;
        finishBiomeTransition();
        gsMod.endMatchIntro();
        gsMod.cinematicCamera.isCinematic = false;
        gsMod.cinematicCamera.letterboxProgress = 0;
        gsMod.resetCameraZoom();
        clearWaveBanner();
        const b = colMod.activeBoss;
        if (b) {
          b.x = 0; b.y = 0; b.arenaCenterX = 0; b.arenaCenterY = 0;
          b.arenaRadius = 520; b.targetArenaRadius = 520; b.phase = 2; b.hasTriggeredPhase2 = true; b.isEnraged = true;
          b.hp = Math.floor(b.maxHp * 0.54);
          p.x = 185; p.y = 110;
          b.actionState = 'CASTING'; b.currentSkill = 'VOID_CRUCIFIX'; b.stateTimer = 110; b.castMax = 145;
          b.crucifixAngle = 0.35; b.isTargetable = true; b.titleTimer = 0;
          if (b.anchors) b.anchors.forEach(a => { a.isTargetable = true; });
          b.currentSkill = 'ECLIPSE_SECTORS';
          apMod.beginArenaPattern(b, p);
          b.currentSkill = 'VOID_CRUCIFIX';
          b.healingZones = [{ x: -140, y: 140, radius: 73, life: 320, maxLife: 420, pulseTimer: 24, tickAcc: 0 }];
        }
        p.iFrames = 999999;
        gsMod.camera.x = p.x - gsMod.cameraViewW / 2;
        gsMod.camera.y = p.y - gsMod.cameraViewH / 2;
        syncHud();
      })()`;

    case 'v1_boss4_death':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, clearWaveBanner, finishBiomeTransition } = await startCleanMatch('KNIGHT', 'ABYSS');
        const bossSelectMod = await import('/src/ui/modals/bossSelectModal.js');
        const p = playerMod.player;
        p.evolvedHammer = true;
        bossSelectMod.launchBossTest(4, 0);
        gsMod.gameState.isPaused = true;
        finishBiomeTransition();
        gsMod.endMatchIntro();
        gsMod.cinematicCamera.isCinematic = false;
        gsMod.cinematicCamera.letterboxProgress = 0;
        gsMod.resetCameraZoom();
        clearWaveBanner();
        const b = colMod.activeBoss;
        if (b) {
          b.x = 0; b.y = 0; b.arenaCenterX = 0; b.arenaCenterY = 0;
          b.arenaRadius = 560; b.targetArenaRadius = 560;
          p.x = 120; p.y = 85;
          b.phase = 3; b.hp = 0; b.actionState = 'DEATH_COLLAPSE';
          b.defeatMaxTimer = 540; b.defeatTimer = 210;
          b.titleTimer = 0;
        }
        p.iFrames = 999999;
        gsMod.camera.x = p.x - gsMod.cameraViewW / 2;
        gsMod.camera.y = p.y - gsMod.cameraViewH / 2;
        await new Promise(r => setTimeout(r, 250));
      })()`;

    case 'v1_modal_levelup_desktop':
    case 'v1_modal_levelup_mobile':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod } = await startCleanMatch('KNIGHT', 'CEMETERY');
        const spawnerMod = await import('/src/entities/enemies/spawner.js');
        const upgMod = await import('/src/ui/modals/upgradeModal.js');
        const p = playerMod.player;
        p.level = 3; p.rerolls = 2; p.auraLvl = 2;
        for (let i = 0; i < 24; i++) {
          const ang = (i / 24) * Math.PI * 2;
          const e = spawnerMod.createEnemy('ZOMBIE', p.x + Math.cos(ang) * 200, p.y + Math.sin(ang) * 200, false);
          e.emergeTimer = 0;
          colMod.enemies.push(e);
        }
        upgMod.queueManualLevelUps(2);
        await new Promise(r => setTimeout(r, 500));
      })()`;

    case 'v1_modal_chest':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod } = await startCleanMatch('ROGUE', 'CEMETERY');
        const chestMod = await import('/src/ui/modals/chestModal.js');
        const p = playerMod.player;
        const sword = p.weapons.find(w => w.type === 'SWORD');
        if (sword) sword.count = 4;
        p.hasWingsPassive = true;
        p.wingsCardCount = 1;
        p.evolvedSword = false;
        chestMod.openChestModal('BOSS');
        await new Promise(r => setTimeout(r, 750));
        const btn = document.getElementById('chest-claim-btn');
        if (btn) btn.click();
        await new Promise(r => setTimeout(r, 450));
      })()`;

    case 'v1_modal_pause_desktop':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod } = await startCleanMatch('KNIGHT', 'DESERT');
        const pauseMod = await import('/src/ui/modals/pauseModal.js');
        const p = playerMod.player;
        p.level = 9; p.auraLvl = 4; p.orbitals = 2;
        const ham = p.weapons.find(w => w.type === 'HAMMER');
        if (ham) ham.count = 3;
        p.hasArmorPassive = true; p.armorCardCount = 1;
        p.hasPowerPassive = true; p.damageCardCount = 1; p.damagePercentBonus = 0.25;
        p.hasWingsPassive = true; p.wingsCardCount = 1;
        gsMod.setFrameCount(214 * 60);
        gsMod.gameState.kills = 482;
        pauseMod.openPause();
        await new Promise(r => setTimeout(r, 450));
      })()`;

    case 'v1_modal_pause_mobile':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod } = await startCleanMatch('ROGUE', 'DESERT');
        const pauseMod = await import('/src/ui/modals/pauseModal.js');
        const p = playerMod.player;
        p.level = 7;
        gsMod.setFrameCount(145 * 60);
        gsMod.gameState.kills = 260;
        pauseMod.openPause();
        await new Promise(r => setTimeout(r, 250));
        const tab = document.querySelector('[data-pause-tab="settings"]');
        if (tab) tab.click();
        await new Promise(r => setTimeout(r, 400));
      })()`;

    case 'v1_hero_death_cinematic':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod, colMod, devMod, clearWaveBanner } = await startCleanMatch('KNIGHT', 'VAMPIRE');
        const spawnerMod = await import('/src/entities/enemies/spawner.js');
        const deathAnimMod = await import('/src/render/deathAnimation.js');
        const rendererMod = await import('/src/render/renderer.js');
        const p = playerMod.player;
        p.level = 8;
        devMod.devCheats.godMode = false;
        p.iFrames = 0;
        for (let i = 0; i < 18; i++) {
          const a = (i / 18) * Math.PI * 2;
          const e = spawnerMod.createEnemy(i % 3 === 0 ? 'BAT' : 'ZOMBIE', Math.cos(a) * 145, Math.sin(a) * 145, false);
          e.emergeTimer = 0;
          colMod.enemies.push(e);
        }
        clearWaveBanner();
        deathAnimMod.startDeathSequence(() => {});
        for (let i = 0; i < 84; i++) deathAnimMod.updateDeathSequence(1.0);
        gsMod.gameState.isPaused = true;
        rendererMod.render();
        await new Promise(r => setTimeout(r, 150));
      })()`;

    case 'v1_modal_gameover':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod } = await startCleanMatch('MAGE', 'VAMPIRE');
        const eventsMod = await import('/src/state/events.js');
        const goMod = await import('/src/ui/modals/gameOverModal.js');
        const p = playerMod.player;
        p.level = 11; p.hp = 0;
        gsMod.setFrameCount(285 * 60);
        gsMod.gameState.kills = 731;
        eventsMod.setLastAttackerInfo({ name: 'Lorde Vampírico', category: 'BOSS', attackName: 'FOICE CARMESIM', damage: 68, enemyType: 'BOSS_1' });
        goMod.openDeathModalReal();
        await new Promise(r => setTimeout(r, 1900));
      })()`;

    case 'v1_modal_victory':
      return `(async () => {
        ${startMatchHelper}
        const { playerMod, gsMod } = await startCleanMatch('KNIGHT', 'ABYSS');
        const goMod = await import('/src/ui/modals/gameOverModal.js');
        const p = playerMod.player;
        p.level = 24;
        p.evolvedHammer = true; p.evolvedAura = true; p.auraLvl = 5; p.hasArmorPassive = true;
        gsMod.setFrameCount(560 * 60);
        gsMod.gameState.kills = 2140;
        window.ledger = { collected: 920, achievements: 450, bossBonus: 1500, total: 2870 };
        window.totalEarnedInRun = 2870;
        goMod.openVictoryModalReal();
        await new Promise(r => setTimeout(r, 1900));
      })()`;

    default:
      return '';
  }
}

async function runLegacyCaptures(cdp, baseUrl, seedUrl) {
  const legacyList = [
    { file: 'orig_charselect_1280x720.png', w: 1280, h: 720, mobile: false, gameplay: false },
    { file: 'orig_charselect_390x844.png', w: 390, h: 844, mobile: true, gameplay: false },
    { file: 'orig_gameplay_1280x720.png', w: 1280, h: 720, mobile: false, gameplay: true },
    { file: 'orig_gameplay_390x844.png', w: 390, h: 844, mobile: true, gameplay: true }
  ];
  for (const leg of legacyList) {
    await seedAndLoadPage(cdp, baseUrl, seedUrl, leg.w, leg.h, leg.mobile, { hord_language: 'pt-BR' });
    if (leg.gameplay) {
      await evalJS(cdp, `(() => { const btn = document.getElementById('confirm-hero-btn'); if (btn) btn.click(); })()`);
      await sleep(400);
      await cdp.send('Input.dispatchKeyEvent', { type: 'keyDown', key: 'd', code: 'KeyD', windowsVirtualKeyCode: 68 });
      await sleep(250);
      await cdp.send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'd', code: 'KeyD', windowsVirtualKeyCode: 68 });
      await sleep(1600);
    }
    const shot = await cdp.send('Page.captureScreenshot', { format: 'png' });
    const outPath = path.join(OUT_DIR, leg.file);
    fs.writeFileSync(outPath, Buffer.from(shot.data, 'base64'));
    console.log('Saved legacy reference:', outPath);
  }
}

const { filter, only, includeLegacy } = parseCliArgs();
const manifest = JSON.parse(fs.readFileSync(MANIFEST_PATH, 'utf8'));
const scenarios = manifest.filter((item) => {
  if (only && !only.has(item.id)) return false;
  if (filter && !item.id.toLowerCase().includes(filter) && !item.group.toLowerCase().includes(filter)) return false;
  return true;
});

const { server, port } = await startStaticServer();
const baseUrl = `http://127.0.0.1:${port}/index.html`;
const seedUrl = `http://127.0.0.1:${port}/__seed`;
const tmpProfile = path.join(LOVE_ROOT, '.chrome-ref-tmp');
fs.mkdirSync(tmpProfile, { recursive: true });

let chromeProc;
let cdp;

const globalTimeout = setTimeout(() => {
  console.error('capture_original timed out after 300s');
  process.exit(1);
}, 300000);

try {
  const devtoolsPort = await new Promise((resolve, reject) => {
    chromeProc = spawn(CHROME_PATH, [
      '--headless=new',
      '--remote-debugging-port=0',
      '--disable-gpu-sandbox',
      '--autoplay-policy=no-user-gesture-required',
      '--no-first-run',
      '--no-default-browser-check',
      `--user-data-dir=${tmpProfile}`,
      'about:blank'
    ], { stdio: ['ignore', 'pipe', 'pipe'] });

    let stderrBuf = '';
    chromeProc.stderr.on('data', (chunk) => {
      stderrBuf += chunk.toString('utf8');
      const m = stderrBuf.match(/DevTools listening on ws:\/\/127\.0\.0\.1:(\d+)\//);
      if (m) resolve(Number(m[1]));
    });
    chromeProc.on('exit', (code) => reject(new Error('Chrome exited early with code ' + code)));
  });

  const targetsRes = await fetch(`http://127.0.0.1:${devtoolsPort}/json/list`);
  const targets = await targetsRes.json();
  const pageTarget = targets.find((t) => t.type === 'page') || targets[0];
  if (!pageTarget?.webSocketDebuggerUrl) {
    throw new Error('No page target found in DevTools');
  }

  cdp = new CDPClient(pageTarget.webSocketDebuggerUrl);
  await cdp.send('Page.enable');
  await cdp.send('Runtime.enable');

  if (includeLegacy) {
    await runLegacyCaptures(cdp, baseUrl, seedUrl);
  }

  let captured = 0;
  for (const item of scenarios) {
    const seed = buildSeedForScenario(item.id);
    await seedAndLoadPage(cdp, baseUrl, seedUrl, item.width, item.height, item.mobile, seed);
    const setupExpr = getScenarioSetupJS(item.id);
    if (setupExpr) {
      await evalJS(cdp, setupExpr);
    }
    await sleep(350);

    const shot = await cdp.send('Page.captureScreenshot', { format: 'png' });
    const outPath = path.join(OUT_DIR, item.refFile);
    fs.writeFileSync(outPath, Buffer.from(shot.data, 'base64'));
    captured++;
    console.log(`[${captured}/${scenarios.length}] Saved ${item.refFile}`);
  }

  console.log(`Capture complete: ${captured} HTML5 reference screenshots saved to ${OUT_DIR}`);
} finally {
  clearTimeout(globalTimeout);
  cdp?.close();
  try { chromeProc?.kill(); } catch (_) {}
  try { server?.close(); } catch (_) {}
  try { fs.rmSync(tmpProfile, { recursive: true, force: true }); } catch (_) {}
}
