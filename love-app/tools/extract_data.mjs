import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const LOVE_ROOT = path.resolve(__dirname, '..');
const ORIGINAL_ROOT = path.resolve(LOVE_ROOT, '..');
const ASSETS_ROOT = path.join(LOVE_ROOT, 'assets');
const CHROME_PATH = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.wav': 'audio/wav'
};

const EXTRACT_HTML = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <title>Hord Slayer LÖVE2D Data & Icon Extractor</title>
</head>
<body>
  <canvas id="game-canvas" width="960" height="640"></canvas>
  <canvas id="banner-canvas" width="960" height="640"></canvas>
  <canvas id="ult-fx-canvas" width="256" height="256"></canvas>
  <div id="hud"></div>
  <div id="boss-hud"></div>
  <div id="character-select-modal"></div>
  <script type="module">
    const log = async (msg) => {
      try {
        await fetch('/log', { method: 'POST', body: String(msg) });
      } catch (_) {}
    };

    const saveText = async (relPath, text) => {
      const res = await fetch('/save?path=' + encodeURIComponent(relPath), {
        method: 'POST',
        headers: { 'Content-Type': 'text/plain; charset=utf-8' },
        body: text
      });
      if (!res.ok) throw new Error('Failed to save ' + relPath);
    };

    const saveBlob = async (relPath, blob) => {
      const res = await fetch('/save?path=' + encodeURIComponent(relPath), {
        method: 'POST',
        headers: { 'Content-Type': 'application/octet-stream' },
        body: blob
      });
      if (!res.ok) throw new Error('Failed to save ' + relPath);
    };

    const canvasToBlob = (canvas) => new Promise((resolve, reject) => {
      canvas.toBlob((b) => b ? resolve(b) : reject(new Error('toBlob null')), 'image/png');
    });

    const saveCanvas = async (relPath, canvas) => {
      const blob = await canvasToBlob(canvas);
      await saveBlob(relPath, blob);
    };

    function renderSvgImage(svgText) {
      return new Promise((resolve, reject) => {
        const img = new Image();
        img.onload = () => resolve(img);
        img.onerror = (e) => reject(new Error('SVG load error'));
        img.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svgText);
      });
    }

    async function main() {
      await log('Loading original ES6 modules...');

      const [
        { default: ptBR },
        { default: en },
        { default: es },
        { default: fr },
        { setLanguage, initI18n }
      ] = await Promise.all([
        import('/src/i18n/locales/pt-BR.js'),
        import('/src/i18n/locales/en.js'),
        import('/src/i18n/locales/es.js'),
        import('/src/i18n/locales/fr.js'),
        import('/src/i18n/index.js')
      ]);

      initI18n();
      setLanguage('pt-BR');

      const langCounts = {
        'pt-BR': Object.keys(ptBR).length,
        en: Object.keys(en).length,
        es: Object.keys(es).length,
        fr: Object.keys(fr).length
      };
      await log('i18n key counts: ' + JSON.stringify(langCounts));

      await saveText('data/i18n_pt-BR.json', JSON.stringify(ptBR, null, 2));
      await saveText('data/i18n_en.json', JSON.stringify(en, null, 2));
      await saveText('data/i18n_es.json', JSON.stringify(es, null, 2));
      await saveText('data/i18n_fr.json', JSON.stringify(fr, null, 2));

      const [
        { CHARACTERS },
        { ENEMY_TYPES, BOSS_TYPES, MINI_BOSS_TYPES, FPS_HEAVY_ENEMY_TYPES },
        { ENEMY_DEATH_PROFILES },
        { STALKER_DASH },
        { NATURAL_ARENAS, HORDE_REGIONS, ARENA_ALIASES },
        { SQUAD_TYPES },
        { META_TALENTS },
        { ACHIEVEMENTS, HERO_UNLOCK_MAP },
        { BESTIARY_ENTRIES },
        { ITEMS, SYNERGIES },
        { upgradesPool, destinyCardsPool },
        axesCfg,
        kaelUltCfg,
        kragdorUltCfg,
        { SFX_REGISTRY, SFX_COOLDOWNS },
        { ICONS, WEAPON_ICONS, PASSIVE_ICONS },
        { UPGRADE_ICONS, REWARD_ICONS },
        gameStateMod
      ] = await Promise.all([
        import('/src/config/characters.js'),
        import('/src/config/enemies.js'),
        import('/src/config/enemyDeaths.js'),
        import('/src/config/stalkerDash.js'),
        import('/src/config/arenas.js'),
        import('/src/config/squads.js'),
        import('/src/config/talents.js'),
        import('/src/config/achievements.js'),
        import('/src/config/bestiary.js'),
        import('/src/config/items.js'),
        import('/src/config/upgrades.js'),
        import('/src/config/axes.js'),
        import('/src/config/kaelUlt.js'),
        import('/src/config/kragdorUlt.js'),
        import('/src/core/audio/sfxRegistry.js'),
        import('/src/ui/icons.js'),
        import('/src/ui/cardIcons.js'),
        import('/src/state/gameState.js')
      ]);

      gameStateMod.gameState.isPaused = true;

      await log('Exporting config JSONs...');
      await saveText('data/characters.json', JSON.stringify(CHARACTERS, null, 2));
      await saveText('data/enemies.json', JSON.stringify({
        enemies: ENEMY_TYPES,
        miniBosses: MINI_BOSS_TYPES,
        bosses: BOSS_TYPES,
        fpsHeavy: [...FPS_HEAVY_ENEMY_TYPES],
        deathProfiles: ENEMY_DEATH_PROFILES,
        stalkerDash: STALKER_DASH
      }, null, 2));
      await saveText('data/arenas.json', JSON.stringify({
        regions: HORDE_REGIONS,
        aliases: ARENA_ALIASES,
        arenas: NATURAL_ARENAS
      }, null, 2));
      await saveText('data/squads.json', JSON.stringify(SQUAD_TYPES, null, 2));
      await saveText('data/talents.json', JSON.stringify(META_TALENTS.map(t => ({
        id: t.id,
        constellation: t.constellation,
        tier: t.tier,
        parent: t.parent || null,
        isKeystone: !!t.isKeystone,
        maxLvl: t.maxLvl,
        costBase: t.costBase,
        costScale: t.costScale
      })), null, 2));
      await saveText('data/achievements.json', JSON.stringify({
        heroUnlockMap: HERO_UNLOCK_MAP,
        achievements: ACHIEVEMENTS.map(a => ({
          id: a.id,
          category: a.category,
          tierId: a.tierId,
          heroKey: a.heroKey || null,
          icon: a.icon,
          rewardGold: a.rewardGold,
          target: a.target,
          isDynamic: !!a.isDynamic
        }))
      }, null, 2));
      await saveText('data/bestiary.json', JSON.stringify(BESTIARY_ENTRIES.map(b => ({
        id: b.id,
        category: b.category,
        threat: b.threat,
        color: b.color,
        hp: b.hp,
        damage: b.damage,
        speedValue: b.speedValue,
        bossId: b.bossId || null
      })), null, 2));
      await saveText('data/items.json', JSON.stringify({
        items: Object.values(ITEMS).map(it => ({
          id: it.id,
          category: it.category,
          icon: it.icon,
          maxLevel: it.maxLevel === Infinity ? 999 : it.maxLevel,
          evolutionId: it.evolutionId || null
        })),
        synergies: SYNERGIES.map(s => ({
          id: s.id,
          weaponId: s.weaponId,
          weaponUpgradeIds: s.weaponUpgradeIds,
          passiveId: s.passiveId
        })),
        weaponIcons: WEAPON_ICONS,
        passiveIcons: PASSIVE_ICONS
      }, null, 2));
      await saveText('data/upgrades.json', JSON.stringify({
        upgrades: upgradesPool.map(u => ({
          id: u.id,
          category: u.category,
          rarity: u.rarity
        })),
        destinyCards: destinyCardsPool.map(u => ({
          id: u.id,
          category: u.category,
          rarity: u.rarity,
          isDestinyCard: !!u.isDestinyCard
        })),
        axes: {
          AXE_BASE_RADIUS: axesCfg.AXE_BASE_RADIUS,
          AXE_MAX_COUNT: axesCfg.AXE_MAX_COUNT,
          AXE_EVOLVED_COUNT: axesCfg.AXE_EVOLVED_COUNT,
          AXE_SPIN_DIRECTION: axesCfg.AXE_SPIN_DIRECTION
        },
        kaelUlt: kaelUltCfg.KAEL_ULT,
        kragdorUlt: kragdorUltCfg.KRAGDOR_ULT
      }, null, 2));
      await saveText('data/sfx_cooldowns.json', JSON.stringify({
        cooldowns: SFX_COOLDOWNS,
        sfxKeys: Object.keys(SFX_REGISTRY)
      }, null, 2));

      // Bake UI Icons Atlas (512x512, 8x8 grid of 64x64 cells)
      const uiKeys = Object.keys(ICONS);
      await log('Baking ui_icons atlas (' + uiKeys.length + ' icons)...');
      const uiCell = 64;
      const uiCols = 8;
      const uiRows = 8;
      const uiCanvas = document.createElement('canvas');
      uiCanvas.width = uiCell * uiCols;
      uiCanvas.height = uiCell * uiRows;
      const uiCtx = uiCanvas.getContext('2d', { alpha: true });
      uiCtx.imageSmoothingEnabled = true;
      uiCtx.imageSmoothingQuality = 'high';
      const uiFrames = {};

      for (let i = 0; i < uiKeys.length; i++) {
        const key = uiKeys[i];
        const inner = ICONS[key].replace(/currentColor/g, '#ffffff');
        const svg = \`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="\${uiCell}" height="\${uiCell}" color="#ffffff" fill="none">\${inner}</svg>\`;
        const img = await renderSvgImage(svg);
        const col = i % uiCols;
        const row = Math.floor(i / uiCols);
        const x = col * uiCell;
        const y = row * uiCell;
        uiCtx.drawImage(img, x, y, uiCell, uiCell);
        const px = uiCtx.getImageData(x, y, uiCell, uiCell).data;
        let nonZero = 0;
        for (let p = 3; p < px.length; p += 4) if (px[p] > 10) nonZero++;
        if (nonZero === 0) throw new Error('Empty ui_icon frame: ' + key);
        uiFrames[key] = { x, y, w: uiCell, h: uiCell };
      }
      await saveCanvas('images/ui_icons.png', uiCanvas);
      await saveText('images/ui_icons.json', JSON.stringify({
        cellW: uiCell,
        cellH: uiCell,
        count: uiKeys.length,
        frames: uiFrames
      }, null, 2));

      // Bake Card Icons Atlas (768x576, 8x6 grid of 96x96 cells)
      const cardEntries = [
        ...Object.entries(UPGRADE_ICONS),
        ...Object.entries(REWARD_ICONS)
      ];
      await log('Baking card_icons atlas (' + cardEntries.length + ' icons)...');
      const cardCell = 96;
      const cardCols = 8;
      const cardRows = Math.max(6, Math.ceil(cardEntries.length / cardCols));
      const cardCanvas = document.createElement('canvas');
      cardCanvas.width = cardCell * cardCols;
      cardCanvas.height = cardCell * cardRows;
      const cardCtx = cardCanvas.getContext('2d', { alpha: true });
      cardCtx.imageSmoothingEnabled = true;
      cardCtx.imageSmoothingQuality = 'high';
      const cardFrames = {};

      for (let i = 0; i < cardEntries.length; i++) {
        const [key, rawSvg] = cardEntries[i];
        const lightMatch = rawSvg.match(/--glyph-light\\s*:\\s*([^;"']+)/);
        const toneMatch = rawSvg.match(/--glyph-tone\\s*:\\s*([^;"']+)/);
        const lightHex = lightMatch ? lightMatch[1].trim() : '#ffffff';
        const toneHex = toneMatch ? toneMatch[1].trim() : '#cbd5e1';
        let cleanSvg = rawSvg
          .replace(/var\\(--glyph-light\\)/g, lightHex)
          .replace(/var\\(--glyph-tone\\)/g, toneHex)
          .replace(/<svg\\s+/, \`<svg width="\${cardCell}" height="\${cardCell}" \`);
        const img = await renderSvgImage(cleanSvg);
        const col = i % cardCols;
        const row = Math.floor(i / cardCols);
        const x = col * cardCell;
        const y = row * cardCell;
        cardCtx.drawImage(img, x, y, cardCell, cardCell);
        cardFrames[key] = { x, y, w: cardCell, h: cardCell };
      }
      await saveCanvas('images/card_icons.png', cardCanvas);
      await saveText('images/card_icons.json', JSON.stringify({
        cellW: cardCell,
        cellH: cardCell,
        count: cardEntries.length,
        frames: cardFrames
      }, null, 2));

      await log('ALL_EXTRACTION_COMPLETE');
      await fetch('/done', { method: 'POST', body: 'ok' });
    }

    main().catch(async (err) => {
      await fetch('/log', { method: 'POST', body: 'FATAL: ' + (err && err.stack ? err.stack : String(err)) });
      await fetch('/done', { method: 'POST', body: 'error:' + String(err) });
    });
  </script>
</body>
</html>`;

function safeJoinAssets(relPath) {
  const clean = relPath.replace(/\\/g, '/').replace(/^\/+/, '');
  const full = path.resolve(ASSETS_ROOT, clean);
  if (!full.startsWith(ASSETS_ROOT)) {
    throw new Error(`Invalid asset path: ${relPath}`);
  }
  return full;
}

let server;
let chromeProc;

const serverReady = new Promise((resolve) => {
  let doneResolve;
  const donePromise = new Promise((res) => { doneResolve = res; });

  server = http.createServer(async (req, res) => {
    const url = new URL(req.url, 'http://127.0.0.1');
    if (req.method === 'GET' && url.pathname === '/extract.html') {
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      res.end(EXTRACT_HTML);
      return;
    }

    if (req.method === 'POST' && url.pathname === '/log') {
      const chunks = [];
      for await (const ch of req) chunks.push(ch);
      console.log('[extract]', Buffer.concat(chunks).toString('utf8'));
      res.writeHead(200); res.end('ok');
      return;
    }

    if (req.method === 'POST' && url.pathname === '/save') {
      try {
        const relPath = url.searchParams.get('path') || '';
        const chunks = [];
        for await (const ch of req) chunks.push(ch);
        const target = safeJoinAssets(relPath);
        fs.mkdirSync(path.dirname(target), { recursive: true });
        fs.writeFileSync(target, Buffer.concat(chunks));
        res.writeHead(200); res.end('saved');
      } catch (e) {
        console.error('[save error]', e);
        res.writeHead(400); res.end(e.message);
      }
      return;
    }

    if (req.method === 'POST' && url.pathname === '/done') {
      const chunks = [];
      for await (const ch of req) chunks.push(ch);
      const status = Buffer.concat(chunks).toString('utf8');
      res.writeHead(200); res.end('bye');
      doneResolve(status);
      return;
    }

    let filePath = path.resolve(ORIGINAL_ROOT, '.' + decodeURIComponent(url.pathname));
    if (!filePath.startsWith(ORIGINAL_ROOT) || !fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
      res.writeHead(404); res.end('Not found');
      return;
    }
    const ext = path.extname(filePath).toLowerCase();
    res.writeHead(200, { 'Content-Type': MIME_TYPES[ext] || 'application/octet-stream' });
    fs.createReadStream(filePath).pipe(res);
  });

  server.listen(0, '127.0.0.1', () => {
    const addr = server.address();
    resolve({ port: addr.port, donePromise });
  });
});

const { port, donePromise } = await serverReady;
console.log(`Extractor server listening on http://127.0.0.1:${port}/extract.html`);

const tmpProfile = path.join(LOVE_ROOT, '.chrome-extract-tmp');
fs.mkdirSync(tmpProfile, { recursive: true });

try {
  chromeProc = spawn(CHROME_PATH, [
    '--headless=new',
    '--disable-gpu-sandbox',
    '--autoplay-policy=no-user-gesture-required',
    '--no-first-run',
    '--no-default-browser-check',
    `--user-data-dir=${tmpProfile}`,
    `http://127.0.0.1:${port}/extract.html`
  ], { stdio: ['ignore', 'pipe', 'pipe'] });

  chromeProc.stderr.on('data', (d) => {
    const s = d.toString().trim();
    if (s && s.includes('ERROR')) console.error('[chrome]', s);
  });

  const timeout = setTimeout(() => {
    console.error('Extraction timed out after 90s!');
    process.exit(1);
  }, 90000);

  const finalStatus = await donePromise;
  clearTimeout(timeout);
  console.log('Extraction finished with status:', finalStatus);
  if (finalStatus !== 'ok') {
    process.exitCode = 1;
  }
} finally {
  try { chromeProc?.kill(); } catch (_) {}
  try { server?.close(); } catch (_) {}
  try { fs.rmSync(tmpProfile, { recursive: true, force: true }); } catch (_) {}
}
