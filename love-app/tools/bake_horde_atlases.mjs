import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const LOVE_ROOT = path.resolve(__dirname, '..');
const ORIGINAL_ROOT = path.resolve(LOVE_ROOT, '..');
const IMG_DIR = path.join(LOVE_ROOT, 'assets', 'images');
const DATA_DIR = path.join(LOVE_ROOT, 'assets', 'data');
const CHROME_PATH = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.wav': 'audio/wav',
  '.ttf': 'font/ttf'
};

const BAKER_HTML = `<!DOCTYPE html>
<html lang="en">
<head><meta charset="UTF-8" /><title>Horde Atlas Baker</title></head>
<body style="margin:0;background:#00000000;">
  <canvas id="game-canvas" width="1280" height="720"></canvas>
  <canvas id="banner-canvas" width="1280" height="720" style="display:none"></canvas>
  <div id="hud" style="display:none"></div>
  <div id="boss-hud" style="display:none"></div>
  <script type="module">
    const reportErr = async (msg) => {
      try {
        await fetch('/error', { method: 'POST', body: String(msg) });
      } catch {}
    };
    window.addEventListener('error', (ev) => reportErr('window.error: ' + (ev.message || ev.error)));
    window.addEventListener('unhandledrejection', (ev) => reportErr('unhandledrejection: ' + (ev.reason?.stack || ev.reason)));
    try {
    const { ENEMY_TYPES, MINI_BOSS_TYPES } = await import('/src/config/enemies.js');
    const { ENEMY_RENDERERS } = await import('/src/render/enemies/index.js');
    const { CUSTOM_ENEMY_RENDERERS, CUSTOM_MINIBOSS_RENDERERS } = await import('/love-app/tools/skins/index.mjs');
    const { setSkinCtx, setSkinFrameCount } = await import('/love-app/tools/skins/skinContext.mjs');
    const ACTIVE_ENEMY_RENDERERS = { ...ENEMY_RENDERERS, ...CUSTOM_ENEMY_RENDERERS };
    const MINIBOSS_RENDERERS = {
      ZOMBIE_ALPHA: await import('/src/render/minibosses/zombieAlphaRenderer.js'),
      PHALANX_LEADER: await import('/src/render/minibosses/phalanxLeaderRenderer.js'),
      SEISMIC_SMASHER: await import('/src/render/minibosses/seismicSmasherRenderer.js'),
      RUST_COLOSSUS: await import('/src/render/minibosses/rustColossusRenderer.js'),
      BLOOD_GARGOYLE: await import('/src/render/minibosses/bloodGargoyleRenderer.js'),
      SPECTRAL_STALKER: await import('/src/render/minibosses/spectralStalkerRenderer.js'),
      QUANTUM_SLICER: await import('/src/render/minibosses/quantumSlicerRenderer.js'),
      ARTILLERY_MECH: await import('/src/render/minibosses/artilleryMechRenderer.js'),
      FIRE_INCINERATOR: await import('/src/render/minibosses/fireIncineratorRenderer.js'),
      SIEGE_CAPTAIN: await import('/src/render/minibosses/siegeCaptainRenderer.js'),
      BROOD_MATRIARCH: await import('/src/render/minibosses/broodMatriarchRenderer.js'),
      MOBILE_HIVE: await import('/src/render/minibosses/mobileHiveRenderer.js'),
      HIGH_OCCULTIST: await import('/src/render/minibosses/highOccultistRenderer.js'),
      RUNIC_WARDEN: await import('/src/render/minibosses/runicWardenRenderer.js'),
      VOID_PRECURSOR: await import('/src/render/minibosses/voidPrecursorRenderer.js'),
      CHAOS_HERALD: await import('/src/render/minibosses/chaosHeraldRenderer.js')
    };
    const ACTIVE_MINIBOSS_RENDERERS = { ...MINIBOSS_RENDERERS, ...CUSTOM_MINIBOSS_RENDERERS };
    const gameStateMod = await import('/src/state/gameState.js');

    const { setMainCtx, setFrameCount, gameState } = gameStateMod;
    gameState.isPaused = true;

    const scratch = document.createElement('canvas');
    scratch.width = 480;
    scratch.height = 480;
    const sctx = scratch.getContext('2d', { alpha: true, willReadFrequently: true });

    const COMMON_TYPES = [
      'ZOMBIE', 'BAT', 'SHIELDED', 'GOLEM', 'EXPLODER', 'NECRO', 'SHOOTER',
      'STALKER', 'SPLITTER', 'SPLITTER_MINI', 'TRAIL_CRAWLER', 'CRYPT_WEAVER',
      'CHAIN_FLAYER', 'BASALT_GARGOYLE', 'TOLL_BELLRINGER', 'PLAGUE_APOTHECARY',
      'RUNE_SCRIBE', 'FORGE_PYREGUARD', 'MAIDEN_THORNS', 'MIRROR_BANSHEE',
      'DULLAHAN_VANGUARD', 'SNIPER_CULTIST', 'VOID_SCAVENGER', 'GRAVE_GORGON',
      'CURSED_CHEST'
    ];

    const MINIBOSS_TYPES = Object.keys(MINIBOSS_RENDERERS);

    function measureAlphaBounds(ctx2d, w, h) {
      const data = ctx2d.getImageData(0, 0, w, h).data;
      let minX = w, minY = h, maxX = -1, maxY = -1, nonZero = 0;
      for (let y = 0; y < h; y++) {
        const rowOff = y * w * 4;
        for (let x = 0; x < w; x++) {
          const a = data[rowOff + x * 4 + 3];
          if (a > 4) {
            nonZero++;
            if (x < minX) minX = x;
            if (x > maxX) maxX = x;
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
        }
      }
      return { minX, minY, maxX, maxY, nonZero };
    }

    function makeMockEnemy(typeKey, cfg, pose, variant, frameStep) {
      const isStrike = pose === 'STRIKE';
      const isWindup = pose === 'WINDUP';
      const isRecovery = pose === 'RECOVERY';
      const isEnraged = pose === 'ENRAGED' || pose === 'ENRAGED_STRIKE' || pose === 'SPIRAL_ENRAGED';
      const isStone = pose === 'STONE';
      const isAirborne = pose === 'AIRBORNE';
      const isSiege = pose === 'SIEGE' || pose === 'BODY_SIEGE';
      const isFlame = pose === 'FLAME';
      const isBoulder = pose === 'BOULDER';
      const isSpiral = pose === 'SPIRAL' || pose === 'SPIRAL_ENRAGED';
      const isDash = pose === 'DASH';
      const isFuse = pose === 'FUSE';
      const isThrow = pose === 'THROW';
      const isWarning = pose === 'WARNING';
      const isBurst = pose === 'BURST';
      const isSleep = pose === 'SLEEP';
      const baseR = cfg.radius || 14;
      const aimAngle = 0;
      const mbActionState = isRecovery
        ? 'RECOVERY'
        : ((isStrike || pose === 'ENRAGED_STRIKE' || isSpiral)
            ? 'STRIKE'
            : ((isWindup || isBoulder) ? 'WINDUP' : 'CHASE'));
      return {
        baseType: typeKey,
        type: typeKey,
        isMiniBoss: !!cfg.isMiniBoss,
        isBoss: false,
        radius: baseR,
        color: cfg.color || '#ffffff',
        variant: variant || 0,
        facing: 1,
        vx: 1,
        vy: 0,
        aimAngle,
        hitFlash: 0,
        freezeTimer: 0,
        slowTimer: 0,
        acidBurnTimer: 0,
        acidStacks: 0,
        fireBurnTimer: 0,
        enraged: isEnraged,
        isStoneForm: isStone,
        isAirborne,
        elevZ: 0,
        isSiegeMode: isSiege,
        isFlamethrowing: isFlame,
        lastFiredBarrel: (typeKey === 'ARTILLERY_MECH' && (isStrike || pose === 'ENRAGED_STRIKE')) ? 'UPPER' : undefined,
        isAwakeMimic: typeKey === 'CURSED_CHEST' ? !isSleep : false,
        currentSkill: isBoulder ? 'BOULDER_TOSS' : (isSpiral ? 'CHAOS_SPIRAL' : null),
        castProgress: isBoulder ? 0.85 : 0,
        spiralAngle: isSpiral ? 0 : undefined,
        combatState: isStrike ? 'STRIKE' : (isWindup ? 'WINDUP' : 'CHASE'),
        actionState: mbActionState,
        stateTimer: isWindup ? 18 : 20,
        windupDuration: 30,
        strikeProgress: isStrike ? 0.55 : 0,
        dashState: isDash ? 'dashing' : 'chase',
        fuseState: isFuse ? 'FUSE' : null,
        fuseTimer: isFuse ? 25 : 0,
        isHookThrown: isThrow,
        hookThrowTimer: isThrow ? 20 : 0,
        spikeBurstTimer: isBurst ? 18 : 0,
        spikeHits: isWarning ? 3 : 0,
        sniperCharge: (typeKey === 'SNIPER_CULTIST' && isWindup) ? 0.90 : 0,
        shieldStaggerTimer: 0,
        leapState: 'none',
        jumpZ: 0,
        seed: 1337 + variant * 17,
        crawlPhaseOffset: 0,
        shieldHp: cfg.shieldHp || 0,
        maxShieldHp: cfg.shieldHp || 0,
        hp: cfg.hp || 100,
        maxHp: cfg.hp || 100
      };
    }

    function pickFrameCountForPose(renderer, step, totalSteps) {
      const freq = typeof renderer?.animationFrequency === 'number'
        ? renderer.animationFrequency
        : 0.18;
      // Map step in [0..totalSteps-1] cleanly over one full 2*PI animation cycle
      return Math.round(((step / totalSteps) * (Math.PI * 2)) / Math.max(0.05, freq));
    }

    function bakeSlot(drawFn, enemy, fc, targetCellSize, preferredScale) {
      const cx = scratch.width / 2;
      const cy = scratch.height / 2;
      const padding = 8;
      const maxHalf = (targetCellSize / 2) - padding;

      let testScale = preferredScale;
      sctx.clearRect(0, 0, scratch.width, scratch.height);
      sctx.save();
      sctx.translate(cx, cy);
      sctx.scale(testScale, testScale);
      setMainCtx(sctx);
      setFrameCount(fc);
      setSkinCtx(sctx);
      setSkinFrameCount(fc);
      drawFn(enemy);
      sctx.restore();

      let bounds = measureAlphaBounds(sctx, scratch.width, scratch.height);
      if (bounds.nonZero < 12) {
        return { empty: true, nonZero: bounds.nonZero };
      }

      const extentLeft = Math.max(1, cx - bounds.minX);
      const extentRight = Math.max(1, bounds.maxX - cx);
      const extentTop = Math.max(1, cy - bounds.minY);
      const extentBot = Math.max(1, bounds.maxY - cy);
      const maxExtent = Math.max(extentLeft, extentRight, extentTop, extentBot);

      if (maxExtent > maxHalf) {
        const shrink = (maxHalf / maxExtent) * 0.96;
        testScale *= shrink;
        sctx.clearRect(0, 0, scratch.width, scratch.height);
        sctx.save();
        sctx.translate(cx, cy);
        sctx.scale(testScale, testScale);
        setMainCtx(sctx);
        setFrameCount(fc);
        drawFn(enemy);
        sctx.restore();
        bounds = measureAlphaBounds(sctx, scratch.width, scratch.height);
      }

      return {
        empty: false,
        nonZero: bounds.nonZero,
        scaleFactor: testScale,
        scratchCanvas: scratch,
        cx,
        cy
      };
    }

    // 1. Build job list for Common Mobs (two 1920x1920 pages, 12x12 = 144 cells of 160x160 each)
    const MOB_CELL = 160;
    const MOB_COLS = 12;
    const MOB_ROWS = 12;
    const MOB_PER_PAGE = MOB_COLS * MOB_ROWS; // 144
    const mobJobs = [];

    for (const typeKey of COMMON_TYPES) {
      const cfg = ENEMY_TYPES[typeKey];
      const renderer = ACTIVE_ENEMY_RENDERERS[typeKey];
      if (!cfg || !renderer || !renderer.draw) {
        throw new Error('Missing config/renderer for mob: ' + typeKey);
      }
      const variants = typeKey === 'ZOMBIE' ? [0, 1, 2, 3] : [0];
      const chaseSteps = typeKey === 'ZOMBIE' ? 4 : 6;
      for (const v of variants) {
        for (let s = 0; s < chaseSteps; s++) {
          mobJobs.push({ typeKey, cfg, renderer, pose: 'CHASE', variant: v, step: s, totalSteps: chaseSteps });
        }
        mobJobs.push({ typeKey, cfg, renderer, pose: 'WINDUP', variant: v, step: 0, totalSteps: 1 });
        if (typeKey === 'ZOMBIE') {
          mobJobs.push({ typeKey, cfg, renderer, pose: 'STRIKE', variant: v, step: 0, totalSteps: 1 });
        }
      }
      if (typeKey === 'GOLEM' || typeKey === 'GRAVE_GORGON' || typeKey === 'DULLAHAN_VANGUARD' || typeKey === 'BAT' || typeKey === 'SHIELDED') {
        mobJobs.push({ typeKey, cfg, renderer, pose: 'STRIKE', variant: 0, step: 0, totalSteps: 1 });
      } else if (typeKey === 'BASALT_GARGOYLE') {
        mobJobs.push({ typeKey, cfg, renderer, pose: 'STRIKE', variant: 0, step: 0, totalSteps: 1 });
        mobJobs.push({ typeKey, cfg, renderer, pose: 'STONE', variant: 0, step: 0, totalSteps: 1 });
      } else if (typeKey === 'EXPLODER') {
        mobJobs.push({ typeKey, cfg, renderer, pose: 'FUSE', variant: 0, step: 0, totalSteps: 1 });
      } else if (typeKey === 'STALKER') {
        mobJobs.push({ typeKey, cfg, renderer, pose: 'DASH', variant: 0, step: 0, totalSteps: 1 });
      } else if (typeKey === 'MAIDEN_THORNS') {
        mobJobs.push({ typeKey, cfg, renderer, pose: 'WARNING', variant: 0, step: 0, totalSteps: 1 });
        mobJobs.push({ typeKey, cfg, renderer, pose: 'BURST', variant: 0, step: 0, totalSteps: 1 });
      } else if (typeKey === 'CURSED_CHEST') {
        mobJobs.push({ typeKey, cfg, renderer, pose: 'SLEEP', variant: 0, step: 0, totalSteps: 1 });
      } else if (typeKey === 'CHAIN_FLAYER') {
        mobJobs.push({ typeKey, cfg, renderer, pose: 'THROW', variant: 0, step: 0, totalSteps: 1 });
      } else if (typeKey === 'SHOOTER' || typeKey === 'NECRO' || typeKey === 'FORGE_PYREGUARD' || typeKey === 'SNIPER_CULTIST') {
        for (let s = 0; s < chaseSteps; s++) {
          mobJobs.push({ typeKey, cfg, renderer, pose: 'BODY', variant: 0, step: s, totalSteps: chaseSteps });
        }
      }
    }

    if (mobJobs.length > MOB_PER_PAGE * 2) {
      throw new Error('Mob jobs exceed 2 pages: ' + mobJobs.length);
    }

    const mobPage1 = document.createElement('canvas');
    mobPage1.width = MOB_COLS * MOB_CELL;
    mobPage1.height = MOB_ROWS * MOB_CELL;
    const mp1 = mobPage1.getContext('2d', { alpha: true });

    const mobPage2 = document.createElement('canvas');
    mobPage2.width = MOB_COLS * MOB_CELL;
    mobPage2.height = MOB_ROWS * MOB_CELL;
    const mp2 = mobPage2.getContext('2d', { alpha: true });

    const mobMeta = {
      cellSize: MOB_CELL,
      pages: [
        { id: 1, file: 'assets/images/mobs_atlas_1.png', width: mobPage1.width, height: mobPage1.height },
        { id: 2, file: 'assets/images/mobs_atlas_2.png', width: mobPage2.width, height: mobPage2.height }
      ],
      frames: {},
      types: {}
    };

    for (let i = 0; i < mobJobs.length; i++) {
      const job = mobJobs[i];
      const page = i < MOB_PER_PAGE ? 1 : 2;
      const localIdx = i % MOB_PER_PAGE;
      const col = localIdx % MOB_COLS;
      const row = Math.floor(localIdx / MOB_COLS);
      const destX = col * MOB_CELL;
      const destY = row * MOB_CELL;

      const enemy = makeMockEnemy(job.typeKey, job.cfg, job.pose, job.variant, job.step);
      const fc = (job.pose === 'CHASE' || job.pose === 'BODY')
        ? pickFrameCountForPose(job.renderer, job.step, job.totalSteps)
        : 15;
      const drawFn = (job.pose === 'BODY' && job.renderer.drawBody) ? job.renderer.drawBody : job.renderer.draw;
      const prefScale = Math.min(2.8, Math.max(1.4, 38 / (job.cfg.radius || 14)));
      const res = bakeSlot(drawFn, enemy, fc, MOB_CELL, prefScale);
      if (res.empty) {
        throw new Error('Empty baked mob cell for ' + job.typeKey + ':' + job.pose + ':' + job.step);
      }

      const targetCtx = page === 1 ? mp1 : mp2;
      const half = MOB_CELL / 2;
      targetCtx.drawImage(
        scratch,
        res.cx - half, res.cy - half, MOB_CELL, MOB_CELL,
        destX, destY, MOB_CELL, MOB_CELL
      );

      const frameKey = job.typeKey === 'ZOMBIE'
        ? \`\${job.typeKey}:v\${job.variant}:\${job.pose}:\${job.step}\`
        : \`\${job.typeKey}:\${job.pose}:\${job.step}\`;

      mobMeta.frames[frameKey] = {
        page,
        x: destX,
        y: destY,
        w: MOB_CELL,
        h: MOB_CELL,
        ox: half,
        oy: half,
        baseRadius: job.cfg.radius || 14,
        scaleFactor: Math.round(res.scaleFactor * 10000) / 10000
      };

      mobMeta.types[job.typeKey] ||= {
        baseRadius: job.cfg.radius || 14,
        chaseSteps: job.typeKey === 'ZOMBIE' ? 4 : 6,
        variants: job.typeKey === 'ZOMBIE' ? 4 : 1,
        poses: []
      };
      if (!mobMeta.types[job.typeKey].poses.includes(job.pose)) {
        mobMeta.types[job.typeKey].poses.push(job.pose);
      }
    }

    // 2. Bake Minibosses into two 2048x2048 pages (8x8 = 64 cells of 256x256 per page = 128 slots)
    const MB_CELL = 256;
    const MB_COLS = 8;
    const MB_ROWS = 8;
    const MB_PER_PAGE = MB_COLS * MB_ROWS; // 64

    const mbPage1 = document.createElement('canvas');
    mbPage1.width = MB_COLS * MB_CELL;
    mbPage1.height = MB_ROWS * MB_CELL;
    const mbCtx1 = mbPage1.getContext('2d', { alpha: true });

    const mbPage2 = document.createElement('canvas');
    mbPage2.width = MB_COLS * MB_CELL;
    mbPage2.height = MB_ROWS * MB_CELL;
    const mbCtx2 = mbPage2.getContext('2d', { alpha: true });

    const mbPages = [
      { id: 1, file: 'assets/images/minibosses_atlas.png', width: mbPage1.width, height: mbPage1.height },
      { id: 2, file: 'assets/images/minibosses_atlas_2.png', width: mbPage2.width, height: mbPage2.height }
    ];
    const mbMeta = {
      cellSize: MB_CELL,
      page: mbPages[0],
      pages: mbPages,
      frames: {},
      types: {}
    };

    const mbJobs = [];
    for (const typeKey of MINIBOSS_TYPES) {
      const cfg = MINI_BOSS_TYPES[typeKey];
      const renderer = ACTIVE_MINIBOSS_RENDERERS[typeKey];
      if (!cfg || !renderer || !renderer.draw) {
        throw new Error('Missing config/renderer for miniboss: ' + typeKey);
      }
      const poses = [
        { pose: 'CHASE', step: 0, fc: 0 },
        { pose: 'CHASE', step: 1, fc: 18 },
        { pose: 'WINDUP', step: 0, fc: 12 },
        { pose: 'STRIKE', step: 0, fc: 24 },
        { pose: 'RECOVERY', step: 0, fc: 0 },
        { pose: 'ENRAGED', step: 0, fc: 0 },
        { pose: 'ENRAGED_STRIKE', step: 0, fc: 24 }
      ];
      if (typeKey === 'BLOOD_GARGOYLE') {
        poses.push({ pose: 'STONE', step: 0, fc: 0 });
        poses.push({ pose: 'AIRBORNE', step: 0, fc: 0 });
      } else if (typeKey === 'CHAOS_HERALD') {
        poses.push({ pose: 'SPIRAL', step: 0, fc: 0 });
        poses.push({ pose: 'SPIRAL_ENRAGED', step: 0, fc: 0 });
      } else if (typeKey === 'ARTILLERY_MECH') {
        poses.push({ pose: 'SIEGE', step: 0, fc: 0 });
        poses.push({ pose: 'BODY', step: 0, fc: 0 });
        poses.push({ pose: 'BODY', step: 1, fc: 18 });
        poses.push({ pose: 'BODY_SIEGE', step: 0, fc: 0 });
      } else if (typeKey === 'FIRE_INCINERATOR') {
        poses.push({ pose: 'FLAME', step: 0, fc: 0 });
        poses.push({ pose: 'BODY', step: 0, fc: 0 });
        poses.push({ pose: 'BODY', step: 1, fc: 18 });
      } else if (typeKey === 'RUST_COLOSSUS') {
        poses.push({ pose: 'BOULDER', step: 0, fc: 12 });
      }
      for (const j of poses) {
        mbJobs.push({ typeKey, cfg, renderer, ...j });
      }
      mbMeta.types[typeKey] = {
        baseRadius: cfg.radius || 28,
        chaseSteps: 2,
        poses: [...new Set(poses.map(p => p.pose))]
      };
    }

    if (mbJobs.length > MB_PER_PAGE * 2) {
      throw new Error('Miniboss jobs exceed 2 pages: ' + mbJobs.length);
    }

    let mbSlot = 0;
    for (const job of mbJobs) {
      const page = mbSlot < MB_PER_PAGE ? 1 : 2;
      const localIdx = mbSlot % MB_PER_PAGE;
      const col = localIdx % MB_COLS;
      const row = Math.floor(localIdx / MB_COLS);
      const destX = col * MB_CELL;
      const destY = row * MB_CELL;

      const enemy = makeMockEnemy(job.typeKey, job.cfg, job.pose, 0, job.step);
      const prefScale = Math.min(2.6, Math.max(1.2, 58 / (job.cfg.radius || 28)));
      const isBodyPose = job.pose === 'BODY' || job.pose === 'BODY_SIEGE';
      const drawFn = (isBodyPose && job.renderer.drawBody) ? job.renderer.drawBody : job.renderer.draw;
      const res = bakeSlot(drawFn, enemy, job.fc, MB_CELL, prefScale);
      if (res.empty) {
        throw new Error('Empty baked miniboss cell for ' + job.typeKey + ':' + job.pose + ':' + job.step);
      }

      const half = MB_CELL / 2;
      const targetCtx = page === 1 ? mbCtx1 : mbCtx2;
      targetCtx.drawImage(
        scratch,
        res.cx - half, res.cy - half, MB_CELL, MB_CELL,
        destX, destY, MB_CELL, MB_CELL
      );

      const frameKey = \`\${job.typeKey}:\${job.pose}:\${job.step}\`;
      mbMeta.frames[frameKey] = {
        page,
        x: destX,
        y: destY,
        w: MB_CELL,
        h: MB_CELL,
        ox: half,
        oy: half,
        baseRadius: job.cfg.radius || 28,
        scaleFactor: Math.round(res.scaleFactor * 10000) / 10000
      };
      mbSlot++;
    }

    const sendImage = async (name, dataUrl) => {
      const r = await fetch('/save_image?name=' + encodeURIComponent(name), {
        method: 'POST',
        headers: { 'Content-Type': 'text/plain' },
        body: dataUrl
      });
      if (!r.ok) throw new Error('Failed to save ' + name);
    };

    const sendJson = async (name, obj) => {
      const r = await fetch('/save_json?name=' + encodeURIComponent(name), {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(obj)
      });
      if (!r.ok) throw new Error('Failed to save ' + name);
    };

    await sendImage('mobs_atlas_1.png', mobPage1.toDataURL('image/png'));
    await sendImage('mobs_atlas_2.png', mobPage2.toDataURL('image/png'));
    await sendImage('minibosses_atlas.png', mbPage1.toDataURL('image/png'));
    await sendImage('minibosses_atlas_2.png', mbPage2.toDataURL('image/png'));
    await sendJson('mobs_atlas.json', mobMeta);
    await sendJson('minibosses_atlas.json', mbMeta);

    await fetch('/done?mobs=' + mobJobs.length + '&minibosses=' + mbSlot);
    } catch (err) {
      await reportErr(err?.stack || err?.message || String(err));
    }
  </script>
</body>
</html>`;

fs.mkdirSync(IMG_DIR, { recursive: true });
fs.mkdirSync(DATA_DIR, { recursive: true });

let doneInfo = null;
let errorInfo = null;
const server = http.createServer((req, res) => {
  const u = new URL(req.url, 'http://127.0.0.1');
  if (u.pathname === '/error' && req.method === 'POST') {
    const chunks = [];
    req.on('data', c => chunks.push(c));
    req.on('end', () => {
      errorInfo = Buffer.concat(chunks).toString('utf8');
      console.error('BAKER PAGE ERROR:', errorInfo);
      res.writeHead(200);
      res.end('ok');
    });
    return;
  }
  if (u.pathname === '/baker.html') {
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
    res.end(BAKER_HTML);
    return;
  }
  if (u.pathname === '/save_image' && req.method === 'POST') {
    const name = path.basename(u.searchParams.get('name') || '');
    const chunks = [];
    req.on('data', c => chunks.push(c));
    req.on('end', () => {
      const raw = Buffer.concat(chunks).toString('utf8');
      const b64 = raw.replace(/^data:image\/png;base64,/, '');
      fs.writeFileSync(path.join(IMG_DIR, name), Buffer.from(b64, 'base64'));
      res.writeHead(200);
      res.end('ok');
    });
    return;
  }
  if (u.pathname === '/save_json' && req.method === 'POST') {
    const name = path.basename(u.searchParams.get('name') || '');
    const chunks = [];
    req.on('data', c => chunks.push(c));
    req.on('end', () => {
      const raw = Buffer.concat(chunks).toString('utf8');
      fs.writeFileSync(path.join(DATA_DIR, name), raw, 'utf8');
      res.writeHead(200);
      res.end('ok');
    });
    return;
  }
  if (u.pathname === '/done') {
    doneInfo = {
      mobs: u.searchParams.get('mobs'),
      minibosses: u.searchParams.get('minibosses')
    };
    res.writeHead(200);
    res.end('ok');
    return;
  }

  let filePath = path.join(ORIGINAL_ROOT, decodeURIComponent(u.pathname));
  if (fs.existsSync(filePath) && fs.statSync(filePath).isFile()) {
    const ext = path.extname(filePath).toLowerCase();
    res.writeHead(200, { 'Content-Type': MIME_TYPES[ext] || 'application/octet-stream' });
    fs.createReadStream(filePath).pipe(res);
  } else {
    res.writeHead(404);
    res.end('not found: ' + u.pathname);
  }
});

await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const port = server.address().port;
const userDataDir = path.join(LOVE_ROOT, '.tmp_chrome_baker');
fs.mkdirSync(userDataDir, { recursive: true });

const chrome = spawn(CHROME_PATH, [
  '--headless=new',
  '--disable-gpu',
  '--no-sandbox',
  '--autoplay-policy=no-user-gesture-required',
  `--user-data-dir=${userDataDir}`,
  '--window-size=1280,720',
  `http://127.0.0.1:${port}/baker.html`
], { stdio: 'inherit' });

const started = Date.now();
while (!doneInfo && !errorInfo && Date.now() - started < 30000) {
  await new Promise(r => setTimeout(r, 150));
}

try { chrome.kill(); } catch {}
server.close();
try { fs.rmSync(userDataDir, { recursive: true, force: true }); } catch {}

if (errorInfo || !doneInfo) {
  console.error('Failed baking horde atlases:', errorInfo || 'timeout');
  process.exit(1);
}

console.log('Baked horde atlases successfully:', doneInfo);
