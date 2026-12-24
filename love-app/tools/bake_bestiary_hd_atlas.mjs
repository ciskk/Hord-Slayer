import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const LOVE_ROOT = path.resolve(__dirname, '..');
const ORIGINAL_ROOT = path.resolve(LOVE_ROOT, '..');
const HD_IMG_DIR = path.join(LOVE_ROOT, 'assets', 'images', 'bestiary_hd');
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
<head><meta charset="UTF-8" /><title>Bestiary HD Atlas Baker</title></head>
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
      const { setMainCtx, setFrameCount, gameState } = await import('/src/state/gameState.js');
      gameState.isPaused = true;

      const COMMON_TYPES = [
        'ZOMBIE', 'BAT', 'SHIELDED', 'GOLEM', 'EXPLODER', 'NECRO', 'SHOOTER',
        'STALKER', 'SPLITTER', 'SPLITTER_MINI', 'TRAIL_CRAWLER', 'CRYPT_WEAVER',
        'CHAIN_FLAYER', 'BASALT_GARGOYLE', 'TOLL_BELLRINGER', 'PLAGUE_APOTHECARY',
        'RUNE_SCRIBE', 'FORGE_PYREGUARD', 'MAIDEN_THORNS', 'MIRROR_BANSHEE',
        'DULLAHAN_VANGUARD', 'SNIPER_CULTIST', 'VOID_SCAVENGER', 'GRAVE_GORGON',
        'CURSED_CHEST'
      ];

      const MINIBOSS_TYPES = [
        'ZOMBIE_ALPHA', 'PHALANX_LEADER', 'SEISMIC_SMASHER', 'RUST_COLOSSUS',
        'BLOOD_GARGOYLE', 'SPECTRAL_STALKER', 'QUANTUM_SLICER', 'ARTILLERY_MECH',
        'FIRE_INCINERATOR', 'SIEGE_CAPTAIN', 'BROOD_MATRIARCH', 'MOBILE_HIVE',
        'HIGH_OCCULTIST', 'RUNIC_WARDEN', 'VOID_PRECURSOR', 'CHAOS_HERALD'
      ];

      const HORDE_FREQ_FALLBACK = {
        BASALT_GARGOYLE: 0.25,
        CURSED_CHEST: 0.25,
        EXPLODER: 0.28,
        VOID_SCAVENGER: 0.32,
        CRYPT_WEAVER: 0.22,
        TRAIL_CRAWLER: 0.22,
        CHAIN_FLAYER: 0.18,
        GRAVE_GORGON: 0.18,
        MIRROR_BANSHEE: 0.16,
        PLAGUE_APOTHECARY: 0.15,
        MAIDEN_THORNS: 0.14,
        DULLAHAN_VANGUARD: 0.18
      };

      const MINIBOSS_FREQ_MAP = {
        ARTILLERY_MECH: Math.PI / 18,
        BLOOD_GARGOYLE: 0.15,
        BROOD_MATRIARCH: 0.16,
        CHAOS_HERALD: 0.10,
        FIRE_INCINERATOR: Math.PI / 18,
        HIGH_OCCULTIST: 0.09,
        MOBILE_HIVE: 0.14,
        PHALANX_LEADER: 0.10,
        QUANTUM_SLICER: 0.12,
        RUST_COLOSSUS: Math.PI / 18,
        SEISMIC_SMASHER: Math.PI / 18,
        SPECTRAL_STALKER: 0.09,
        VOID_PRECURSOR: 0.075,
        ZOMBIE_ALPHA: 0.11
      };

      const SCRATCH_SIZE = 1024;
      const HALF_SCRATCH = SCRATCH_SIZE / 2;
      const CELL = 512;
      const HALF_CELL = CELL / 2;
      const PADDING = 20;
      const MAX_HALF = HALF_CELL - PADDING; // 236 px
      const TOTAL_FRAMES = 4;

      const scratch = document.createElement('canvas');
      scratch.width = SCRATCH_SIZE;
      scratch.height = SCRATCH_SIZE;
      const sctx = scratch.getContext('2d', { alpha: true, willReadFrequently: true });

      const frameCanvases = [];
      const frameCtxs = [];
      for (let i = 0; i < TOTAL_FRAMES; i++) {
        const c = document.createElement('canvas');
        c.width = CELL;
        c.height = CELL;
        frameCanvases.push(c);
        frameCtxs.push(c.getContext('2d', { alpha: true, willReadFrequently: true }));
      }

      const sheet1 = document.createElement('canvas');
      sheet1.width = CELL;
      sheet1.height = CELL;
      const sheet1Ctx = sheet1.getContext('2d', { alpha: true });

      const sheet4 = document.createElement('canvas');
      sheet4.width = CELL * 2;
      sheet4.height = CELL * 2;
      const sheet4Ctx = sheet4.getContext('2d', { alpha: true });

      function makeMockEnemy(typeKey, cfg, isMiniBoss) {
        const baseR = cfg.radius || (isMiniBoss ? 24 : 18);
        return {
          baseType: typeKey,
          type: typeKey,
          isMiniBoss: !!isMiniBoss,
          isBoss: false,
          radius: baseR,
          color: cfg.color || '#ffffff',
          variant: 0,
          facing: 1,
          vx: 1,
          vy: 0,
          aimAngle: 0,
          hitFlash: 0,
          freezeTimer: 0,
          slowTimer: 0,
          acidBurnTimer: 0,
          acidStacks: 0,
          fireBurnTimer: 0,
          enraged: false,
          isStoneForm: false,
          isAirborne: false,
          elevZ: 0,
          isSiegeMode: false,
          isFlamethrowing: false,
          isAwakeMimic: true,
          eatenGemsCount: 3,
          gorgonStacks: 2,
          spikeHits: 4,
          currentSkill: null,
          castProgress: 0,
          combatState: 'CHASE',
          actionState: 'CHASE',
          stateTimer: 20,
          windupDuration: 30,
          strikeProgress: 0,
          dashState: 'chase',
          fuseState: null,
          fuseTimer: 0,
          spikeBurstTimer: 0,
          shieldStaggerTimer: 0,
          leapState: 'none',
          jumpZ: 0,
          seed: 1337,
          crawlPhaseOffset: 0,
          shieldHp: cfg.shieldHp || 0,
          maxShieldHp: cfg.shieldHp || 0,
          hp: cfg.hp || 100,
          maxHp: cfg.hp || 100
        };
      }

      function resolveAnimFreq(typeKey, renderer, enemy, isMiniBoss) {
        if (isMiniBoss) {
          return MINIBOSS_FREQ_MAP[typeKey] || 0.12;
        }
        const af = renderer?.animationFrequency;
        if (typeof af === 'function') {
          const v = af(enemy);
          if (typeof v === 'number' && Number.isFinite(v) && v > 0) return v;
        } else if (typeof af === 'number' && Number.isFinite(af) && af > 0) {
          return af;
        }
        return HORDE_FREQ_FALLBACK[typeKey] || 0.18;
      }

      function measureAlphaBounds(ctx2d, w, h, cx, cy) {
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
        if (nonZero === 0) {
          return { minX, minY, maxX, maxY, nonZero, maxExtent: 0 };
        }
        const maxExtent = Math.max(
          Math.max(1, cx - minX),
          Math.max(1, maxX - cx),
          Math.max(1, cy - minY),
          Math.max(1, maxY - cy)
        );
        return { minX, minY, maxX, maxY, nonZero, maxExtent };
      }

      function renderToScratch(drawFn, enemy, fc, scale) {
        sctx.clearRect(0, 0, SCRATCH_SIZE, SCRATCH_SIZE);
        sctx.save();
        sctx.translate(HALF_SCRATCH, HALF_SCRATCH);
        sctx.scale(scale, scale);
        setMainCtx(sctx);
        setFrameCount(fc);
        setSkinCtx(sctx);
        setSkinFrameCount(fc);
        drawFn(enemy);
        sctx.restore();
      }

      function bytesEqual(a, b) {
        if (a.length !== b.length) return false;
        for (let i = 0; i < a.length; i++) {
          if (a[i] !== b[i]) return false;
        }
        return true;
      }

      const sendImage = async (name, dataUrl) => {
        const r = await fetch('/save_image?name=' + encodeURIComponent(name), {
          method: 'POST',
          headers: { 'Content-Type': 'text/plain' },
          body: dataUrl
        });
        if (!r.ok) throw new Error('Failed to save image ' + name);
      };

      const sendJson = async (name, obj) => {
        const r = await fetch('/save_json?name=' + encodeURIComponent(name), {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify(obj)
        });
        if (!r.ok) throw new Error('Failed to save json ' + name);
      };

      const jobs = [];
      for (const typeKey of COMMON_TYPES) {
        const cfg = ENEMY_TYPES[typeKey];
        const renderer = ACTIVE_ENEMY_RENDERERS[typeKey];
        if (!cfg || !renderer || !renderer.draw) {
          throw new Error('Missing config/renderer for mob: ' + typeKey);
        }
        jobs.push({ typeKey, cfg, renderer, isMiniBoss: false });
      }
      for (const typeKey of MINIBOSS_TYPES) {
        const cfg = MINI_BOSS_TYPES[typeKey];
        const renderer = ACTIVE_MINIBOSS_RENDERERS[typeKey];
        if (!cfg || !renderer || !renderer.draw) {
          throw new Error('Missing config/renderer for miniboss: ' + typeKey);
        }
        jobs.push({ typeKey, cfg, renderer, isMiniBoss: true });
      }

      const atlasMeta = {
        cellSize: CELL,
        creatures: {}
      };
      let staticCount = 0;
      let animCount = 0;

      for (const job of jobs) {
        const enemy = makeMockEnemy(job.typeKey, job.cfg, job.isMiniBoss);
        const baseRadius = enemy.radius;
        const freq = resolveAnimFreq(job.typeKey, job.renderer, enemy, job.isMiniBoss);
        const fcs = [];
        for (let s = 0; s < TOTAL_FRAMES; s++) {
          fcs.push(Math.round(((s / TOTAL_FRAMES) * Math.PI * 2) / Math.max(0.05, freq)));
        }

        // Pass 1: probe uniform scale across all 4 frames
        let probeScale = 110 / baseRadius;
        let maxExtent = 0;
        let minNonZero = Infinity;
        for (let attempt = 0; attempt < 10; attempt++) {
          maxExtent = 0;
          minNonZero = Infinity;
          for (let s = 0; s < TOTAL_FRAMES; s++) {
            renderToScratch(job.renderer.draw, enemy, fcs[s], probeScale);
            const b = measureAlphaBounds(sctx, SCRATCH_SIZE, SCRATCH_SIZE, HALF_SCRATCH, HALF_SCRATCH);
            if (b.nonZero < minNonZero) minNonZero = b.nonZero;
            if (b.maxExtent > maxExtent) maxExtent = b.maxExtent;
          }
          if (minNonZero < 100) {
            throw new Error('Empty or tiny render for ' + job.typeKey + ' (nonZero=' + minNonZero + ')');
          }
          if (maxExtent < 488) break;
          probeScale *= 0.5;
        }
        if (maxExtent <= 0 || maxExtent >= 488) {
          throw new Error('Failed to fit probeScale for ' + job.typeKey + ' (maxExtent=' + maxExtent + ')');
        }

        let scaleFactor = probeScale * (MAX_HALF / maxExtent) * 0.96;

        // Pass 2: render final frames at exact uniform scaleFactor (with single safety nudge if > 252px)
        let finalBounds = [];
        for (let pass = 0; pass < 2; pass++) {
          finalBounds = [];
          let finalMaxExtent = 0;
          for (let s = 0; s < TOTAL_FRAMES; s++) {
            renderToScratch(job.renderer.draw, enemy, fcs[s], scaleFactor);
            const b = measureAlphaBounds(sctx, SCRATCH_SIZE, SCRATCH_SIZE, HALF_SCRATCH, HALF_SCRATCH);
            if (b.nonZero < 100) {
              throw new Error('Empty final frame for ' + job.typeKey + ' step=' + s);
            }
            if (b.maxExtent > finalMaxExtent) finalMaxExtent = b.maxExtent;
            finalBounds.push(b);

            const fctx = frameCtxs[s];
            fctx.clearRect(0, 0, CELL, CELL);
            fctx.drawImage(
              scratch,
              HALF_SCRATCH - HALF_CELL, HALF_SCRATCH - HALF_CELL, CELL, CELL,
              0, 0, CELL, CELL
            );
          }
          if (finalMaxExtent <= HALF_CELL - 4) break;
          if (pass === 0) {
            scaleFactor *= 0.96;
          } else {
            throw new Error('Clipped frame for ' + job.typeKey + ' (finalMaxExtent=' + finalMaxExtent + ')');
          }
        }

        // Static-frame deduplication across all 4 frames
        const refData = frameCtxs[0].getImageData(0, 0, CELL, CELL).data;
        let allSame = true;
        for (let s = 1; s < TOTAL_FRAMES; s++) {
          const curData = frameCtxs[s].getImageData(0, 0, CELL, CELL).data;
          if (!bytesEqual(refData, curData)) {
            allSame = false;
            break;
          }
        }

        const animSpeed = Math.round(Math.min(9.0, Math.max(2.5, (freq * 60 / (Math.PI * 2)) * 4)) * 100) / 100;
        const fileName = job.typeKey + '.png';
        const relFile = 'assets/images/bestiary_hd/' + fileName;

        if (allSame) {
          sheet1Ctx.clearRect(0, 0, CELL, CELL);
          sheet1Ctx.drawImage(frameCanvases[0], 0, 0);
          await sendImage(fileName, sheet1.toDataURL('image/png'));
          atlasMeta.creatures[job.typeKey] = {
            file: relFile,
            width: CELL,
            height: CELL,
            cellSize: CELL,
            cols: 1,
            rows: 1,
            frames: 1,
            ox: HALF_CELL,
            oy: HALF_CELL,
            baseRadius,
            scaleFactor: Math.round(scaleFactor * 10000) / 10000,
            animSpeed
          };
          staticCount++;
        } else {
          sheet4Ctx.clearRect(0, 0, CELL * 2, CELL * 2);
          for (let s = 0; s < TOTAL_FRAMES; s++) {
            const col = s % 2;
            const row = Math.floor(s / 2);
            sheet4Ctx.drawImage(frameCanvases[s], col * CELL, row * CELL);
          }
          await sendImage(fileName, sheet4.toDataURL('image/png'));
          atlasMeta.creatures[job.typeKey] = {
            file: relFile,
            width: CELL * 2,
            height: CELL * 2,
            cellSize: CELL,
            cols: 2,
            rows: 2,
            frames: TOTAL_FRAMES,
            ox: HALF_CELL,
            oy: HALF_CELL,
            baseRadius,
            scaleFactor: Math.round(scaleFactor * 10000) / 10000,
            animSpeed
          };
          animCount++;
        }
      }

      await sendJson('bestiary_hd_atlas.json', atlasMeta);
      await fetch('/done?total=' + jobs.length + '&animated=' + animCount + '&static=' + staticCount);
    } catch (err) {
      await reportErr(err?.stack || err?.message || String(err));
    }
  </script>
</body>
</html>`;

// Clean stale PNGs in bestiary_hd/ before baking
fs.mkdirSync(HD_IMG_DIR, { recursive: true });
for (const entry of fs.readdirSync(HD_IMG_DIR)) {
  if (entry.toLowerCase().endsWith('.png')) {
    fs.unlinkSync(path.join(HD_IMG_DIR, entry));
  }
}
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
  const writeFileSafe = (targetPath, data, enc) => {
    const tmpPath = targetPath + '.tmp';
    const sab = new Int32Array(new SharedArrayBuffer(4));
    for (let attempt = 0; attempt < 10; attempt++) {
      try {
        if (enc) fs.writeFileSync(tmpPath, data, enc);
        else fs.writeFileSync(tmpPath, data);
        fs.renameSync(tmpPath, targetPath);
        return;
      } catch (err) {
        const code = err && err.code;
        if (attempt < 9 && (code === 'UNKNOWN' || code === 'EBUSY' || code === 'EPERM' || code === 'EACCES')) {
          Atomics.wait(sab, 0, 0, 80);
          continue;
        }
        try { if (fs.existsSync(tmpPath)) fs.unlinkSync(tmpPath); } catch {}
        throw err;
      }
    }
  };
  if (u.pathname === '/save_image' && req.method === 'POST') {
    const name = path.basename(u.searchParams.get('name') || '');
    const chunks = [];
    req.on('data', c => chunks.push(c));
    req.on('end', () => {
      const raw = Buffer.concat(chunks).toString('utf8');
      const b64 = raw.replace(/^data:image\/png;base64,/, '');
      writeFileSafe(path.join(HD_IMG_DIR, name), Buffer.from(b64, 'base64'));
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
      writeFileSafe(path.join(DATA_DIR, name), raw, 'utf8');
      res.writeHead(200);
      res.end('ok');
    });
    return;
  }
  if (u.pathname === '/done') {
    doneInfo = {
      total: u.searchParams.get('total'),
      animated: u.searchParams.get('animated'),
      static: u.searchParams.get('static')
    };
    res.writeHead(200);
    res.end('ok');
    return;
  }

  const filePath = path.join(ORIGINAL_ROOT, decodeURIComponent(u.pathname));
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
const userDataDir = path.join(LOVE_ROOT, '.tmp_chrome_bestiary_hd_baker');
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
while (!doneInfo && !errorInfo && Date.now() - started < 60000) {
  await new Promise(r => setTimeout(r, 150));
}

try { chrome.kill(); } catch {}
server.close();
try { fs.rmSync(userDataDir, { recursive: true, force: true }); } catch {}

if (errorInfo || !doneInfo) {
  console.error('Failed baking bestiary HD atlases:', errorInfo || 'timeout');
  process.exit(1);
}

console.log('Baked bestiary HD atlases successfully:', doneInfo);
