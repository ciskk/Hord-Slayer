// Final Approved HD Card Icons Baker — Hord Slayer (LÖVE 11.5)
// Renders all 39 user-approved icons from ./card_icons_src/*.js at 192x192 per cell
// inside a POT 2048x1024 atlas (8 cols x 5 rows) with strict per-cell clipping for clean mipmaps.
// Zero external dependencies (uses Node.js + headless Chrome Canvas 2D).

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const LOVE_ROOT = path.resolve(__dirname, '..');
const SRC_DIR = path.join(__dirname, 'card_icons_src');
const FONTS_DIR = path.join(LOVE_ROOT, 'assets', 'fonts');
const OUT_PNG = path.join(LOVE_ROOT, 'assets', 'images', 'card_icons.png');
const OUT_JSON = path.join(LOVE_ROOT, 'assets', 'images', 'card_icons.json');
const CHROME_PATH = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';

let auditOutPath = null;
for (const arg of process.argv.slice(2)) {
  if (arg.startsWith('--audit=')) {
    auditOutPath = arg.slice('--audit='.length).replace(/^["']|["']$/g, '');
  }
}

// Exact 39 keys in card_icons.json grid order (8 columns x 5 rows)
// paired with the exact user-approved source module, key, and variant badge.
const SELECTION = [
  // Row 0
  { id: 'axe_speed',             src: 'b1',    variant: 'C',  badge: '1C',   rarity: 'rare' },
  { id: 'axe_extra',             src: 'b1',    variant: 'B',  badge: '2B',   rarity: 'legend' },
  { id: 'axe_radius',            src: 'b1rev', variant: 'V2', badge: '3V2',  rarity: 'rare' },
  { id: 'potion_volley',         src: 'b1',    variant: 'C',  badge: '4C',   rarity: 'legend' },
  { id: 'potion_potency',        src: 'b1',    variant: 'B',  badge: '5B',   rarity: 'rare' },
  { id: 'staff_projectiles',     src: 'b1',    variant: 'B',  badge: '6B',   rarity: 'rare' },
  { id: 'staff_pierce',          src: 'b1',    variant: 'B',  badge: '7B',   rarity: 'rare' },
  { id: 'sword_extra',           src: 'b1rev', variant: 'V1', badge: '8V1',  rarity: 'rare' },
  // Row 1
  { id: 'sword_speed',           src: 'b1rev', variant: 'V1', badge: '9V1',  rarity: 'rare' },
  { id: 'hammer_crush',          src: 'b1rev', variant: 'V2', badge: '10V2', rarity: 'rare' },
  { id: 'hammer_impact',         src: 'b1',    variant: 'B',  badge: '11B',  rarity: 'rare' },
  { id: 'frost_passive',         src: 'b2',    variant: 'C',  badge: '12C',  rarity: 'rare' },
  { id: 'dmg',                   src: 'b2',    variant: 'B',  badge: '13B',  rarity: 'common' },
  { id: 'haste',                 src: 'b2',    variant: 'A',  badge: '14A',  rarity: 'rare' },
  { id: 'ult_cooldown',          src: 'b2',    variant: 'C',  badge: '15C',  rarity: 'rare' },
  { id: 'wings',                 src: 'b2rev', variant: 'V2', badge: '16V2', rarity: 'common' },
  // Row 2
  { id: 'crit',                  src: 'b2',    variant: 'C',  badge: '17C',  rarity: 'rare' },
  { id: 'magnet',                src: 'b2',    variant: 'C',  badge: '18C',  rarity: 'common' },
  { id: 'aura',                  src: 'b2',    variant: 'C',  badge: '19C',  rarity: 'rare' },
  { id: 'orbitals',              src: 'b2',    variant: 'B',  badge: '20B',  rarity: 'rare' },
  { id: 'armor',                 src: 'b2',    variant: 'C',  badge: '21C',  rarity: 'common' },
  { id: 'heal',                  src: 'b2',    variant: 'C',  badge: '22C',  rarity: 'common' },
  { id: 'blessing',              src: 'b4',    variant: 'B',  badge: '37B',  rarity: 'legend' },
  { id: 'destiny_berserker',     src: 'b3',    variant: 'B',  badge: '23B',  rarity: 'cursed' },
  // Row 3
  { id: 'destiny_titan',         src: 'b3',    variant: 'C',  badge: '24C',  rarity: 'cursed' },
  { id: 'destiny_arcane_frenzy', src: 'b3',    variant: 'B',  badge: '25B',  rarity: 'cursed' },
  { id: 'destiny_midas',         src: 'b3',    variant: 'C',  badge: '26C',  rarity: 'cursed' },
  { id: 'destiny_executioner',   src: 'b3',    variant: 'B',  badge: '27B',  rarity: 'cursed' },
  { id: 'destiny_spectral',      src: 'b3rev', variant: 'V3', badge: '28V3', rarity: 'cursed' },
  { id: 'destiny_temporal_rift', src: 'b3',    variant: 'C',  badge: '29C',  rarity: 'cursed' },
  { id: 'evolved_sword',         src: 'b4',    variant: 'B',  badge: '30B',  rarity: 'legend' },
  { id: 'evolved_axe',           src: 'b4',    variant: 'A',  badge: '31A',  rarity: 'legend' },
  // Row 4
  { id: 'evolved_potion',        src: 'b4',    variant: 'A',  badge: '32A',  rarity: 'legend' },
  { id: 'evolved_hammer',        src: 'b4',    variant: 'B',  badge: '33B',  rarity: 'legend' },
  { id: 'evolved_staff',         src: 'b4',    variant: 'A',  badge: '34A',  rarity: 'legend' },
  { id: 'evolved_orbitals',      src: 'b4',    variant: 'B',  badge: '35B',  rarity: 'legend' },
  { id: 'evolved_aura',          src: 'b4',    variant: 'A',  badge: '36A',  rarity: 'legend' },
  { id: 'blood_tribute',         src: 'b4',    variant: 'C',  badge: '38C',  rarity: 'legend' },
  { id: 'soul_transmutation',    src: 'b4',    variant: 'C',  badge: '39C',  rarity: 'legend' },
];

const COLS = 8;
const ROWS = 5;
const CELL = 192;
const ATLAS_W = 2048;
const ATLAS_H = 1024;

const BAKER_HTML = `<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="UTF-8" />
<title>Hord Slayer — Final Card Icons Baker (39 Approved)</title>
<style>
@font-face { font-family: 'CinzelB'; src: url('/fonts/Cinzel-Bold.ttf') format('truetype'); font-weight: 700; }
@font-face { font-family: 'MonoB'; src: url('/fonts/JetBrainsMono-Bold.ttf') format('truetype'); font-weight: 700; }
body { margin: 0; background: transparent; }
</style>
</head>
<body>
<script type="module">
import { DRAWERS_BATCH1 } from '/card_icons_src/icons_batch1.js';
import { DRAWERS_BATCH1_REV } from '/card_icons_src/icons_batch1_rev.js';
import { DRAWERS_BATCH2 } from '/card_icons_src/icons_batch2.js';
import { DRAWERS_BATCH2_REV } from '/card_icons_src/icons_batch2_rev.js';
import { DRAWERS_BATCH3 } from '/card_icons_src/icons_batch3.js';
import { DRAWERS_BATCH3_REV } from '/card_icons_src/icons_batch3_rev.js';
import { DRAWERS_BATCH4 } from '/card_icons_src/icons_batch4.js';

const SOURCES = {
  b1: DRAWERS_BATCH1,
  b1rev: DRAWERS_BATCH1_REV,
  b2: DRAWERS_BATCH2,
  b2rev: DRAWERS_BATCH2_REV,
  b3: DRAWERS_BATCH3,
  b3rev: DRAWERS_BATCH3_REV,
  b4: DRAWERS_BATCH4,
};

const SELECTION = ${JSON.stringify(SELECTION)};
const COLS = ${COLS};
const ROWS = ${ROWS};
const CELL = ${CELL};
const ATLAS_W = ${ATLAS_W};
const ATLAS_H = ${ATLAS_H};
const WANT_AUDIT = ${JSON.stringify(Boolean(auditOutPath))};
const TAU = Math.PI * 2;

function rgba(hex, a = 1) {
  const h = hex.replace('#', '');
  return 'rgba(' + parseInt(h.slice(0,2),16) + ',' + parseInt(h.slice(2,4),16) + ',' + parseInt(h.slice(4,6),16) + ',' + a + ')';
}

function accentFor(r) {
  if (r === 'cursed') return '#c084fc';
  if (r === 'legend') return '#ffd166';
  if (r === 'rare') return '#00f5d4';
  return '#94a3b8';
}

function drawAuditSheet(atlasCv) {
  const TILE_W = 196, TILE_H = 196, GAP = 14, PAD = 28, HEAD = 96;
  const W = PAD * 2 + COLS * TILE_W + (COLS - 1) * GAP;
  const H = HEAD + ROWS * TILE_H + (ROWS - 1) * GAP + PAD;
  const cv = document.createElement('canvas');
  cv.width = W; cv.height = H;
  const ctx = cv.getContext('2d');

  const bg = ctx.createRadialGradient(W * 0.5, 140, 40, W * 0.5, H * 0.5, Math.max(W, H) * 0.78);
  bg.addColorStop(0, '#181c2c'); bg.addColorStop(0.6, '#0c0f18'); bg.addColorStop(1, '#040508');
  ctx.fillStyle = bg; ctx.fillRect(0, 0, W, H);

  ctx.font = '700 28px CinzelB'; ctx.fillStyle = '#fff6df';
  ctx.fillText('HORD SLAYER — ATLAS FINAL APROVADO (39 ÍCONES)', PAD, 46);
  ctx.font = '700 13px MonoB'; ctx.fillStyle = '#94a3b8';
  ctx.fillText('card_icons.png (2048×1024 POT • células 192×192 • grade 8×5) • Prévia real em pedestal escuro + miniatura 40px', PAD, 72);

  for (let i = 0; i < SELECTION.length; i++) {
    const item = SELECTION[i];
    const col = i % COLS;
    const row = Math.floor(i / COLS);
    const tx = PAD + col * (TILE_W + GAP);
    const ty = HEAD + row * (TILE_H + GAP);
    const isCursed = item.rarity === 'cursed';
    const accent = accentFor(item.rarity);

    const pg = ctx.createRadialGradient(tx + TILE_W * 0.5, ty + TILE_H * 0.45, 6, tx + TILE_W * 0.5, ty + TILE_H * 0.5, TILE_W * 0.65);
    if (isCursed) {
      pg.addColorStop(0, 'rgba(168,85,247,0.28)'); pg.addColorStop(0.75, 'rgba(10,5,20,0.96)'); pg.addColorStop(1, 'rgba(10,5,20,0.98)');
    } else {
      pg.addColorStop(0, '#101626'); pg.addColorStop(1, '#06080e');
    }
    ctx.beginPath(); ctx.roundRect(tx, ty, TILE_W, TILE_H, 14);
    ctx.fillStyle = pg; ctx.fill();
    ctx.strokeStyle = rgba(accent, 0.72); ctx.lineWidth = 1.5; ctx.stroke();

    // Large 104px preview
    ctx.imageSmoothingEnabled = true; ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(atlasCv, col * CELL, row * CELL, CELL, CELL, tx + (TILE_W - 104) * 0.5, ty + 28, 104, 104);

    // 40px miniature inside corner
    ctx.beginPath(); ctx.roundRect(tx + TILE_W - 50, ty + 8, 42, 42, 8);
    ctx.fillStyle = isCursed ? 'rgba(10,5,20,0.95)' : '#06080e'; ctx.fill();
    ctx.strokeStyle = rgba(accent, 0.45); ctx.lineWidth = 1; ctx.stroke();
    ctx.drawImage(atlasCv, col * CELL, row * CELL, CELL, CELL, tx + TILE_W - 49, ty + 9, 40, 40);

    // Chosen badge top-left
    ctx.beginPath(); ctx.roundRect(tx + 8, ty + 8, 44, 20, 5);
    ctx.fillStyle = rgba(accent, 0.18); ctx.fill();
    ctx.strokeStyle = rgba(accent, 0.65); ctx.lineWidth = 1; ctx.stroke();
    ctx.font = '700 11px MonoB'; ctx.fillStyle = '#fff6df'; ctx.textAlign = 'center';
    ctx.fillText(item.badge, tx + 30, ty + 22); ctx.textAlign = 'left';

    // Exact key + coordinates bottom
    ctx.font = '700 11px MonoB'; ctx.fillStyle = '#e2e8f0'; ctx.textAlign = 'center';
    ctx.fillText(item.id, tx + TILE_W * 0.5, ty + TILE_H - 28);
    ctx.font = '700 10px MonoB'; ctx.fillStyle = '#64748b';
    ctx.fillText('(' + (col * CELL) + ', ' + (row * CELL) + ')', tx + TILE_W * 0.5, ty + TILE_H - 12);
    ctx.textAlign = 'left';
  }
  return cv;
}

(async () => {
  try {
    await document.fonts.ready;
    const atlas = document.createElement('canvas');
    atlas.width = ATLAS_W;
    atlas.height = ATLAS_H;
    const ctx = atlas.getContext('2d');
    ctx.clearRect(0, 0, ATLAS_W, ATLAS_H);

    const frames = {};
    for (let i = 0; i < SELECTION.length; i++) {
      const item = SELECTION[i];
      const mod = SOURCES[item.src];
      const fn = mod && mod[item.id] && mod[item.id][item.variant];
      if (typeof fn !== 'function') {
        throw new Error('Missing drawer for ' + item.id + ' (' + item.src + '.' + item.variant + ')');
      }
      const col = i % COLS;
      const row = Math.floor(i / COLS);
      const cx = col * CELL;
      const cy = row * CELL;

      // Strict per-cell clipping prevents ANY mipmap bleed across adjacent 192x192 cells
      ctx.save();
      ctx.beginPath();
      ctx.rect(cx, cy, CELL, CELL);
      ctx.clip();
      ctx.translate(cx + CELL * 0.5, cy + CELL * 0.5);
      ctx.lineJoin = 'round';
      ctx.lineCap = 'round';
      fn(ctx);
      ctx.restore();

      frames[item.id] = { x: cx, y: cy, w: CELL, h: CELL };
    }

    const meta = {
      cellW: CELL,
      cellH: CELL,
      count: SELECTION.length,
      frames,
    };

    const pngBlob = await new Promise((res) => atlas.toBlob(res, 'image/png'));
    const r1 = await fetch('/save-png', { method: 'POST', body: await pngBlob.arrayBuffer() });
    if (!r1.ok) throw new Error('Failed to save PNG');

    const r2 = await fetch('/save-json', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(meta, null, 2),
    });
    if (!r2.ok) throw new Error('Failed to save JSON');

    if (WANT_AUDIT) {
      const auditCv = drawAuditSheet(atlas);
      const auditBlob = await new Promise((res) => auditCv.toBlob(res, 'image/png'));
      const r3 = await fetch('/save-audit', { method: 'POST', body: await auditBlob.arrayBuffer() });
      if (!r3.ok) throw new Error('Failed to save audit PNG');
    }

    await fetch('/done', { method: 'POST' });
  } catch (err) {
    await fetch('/error', { method: 'POST', body: String(err && err.stack || err) });
  }
})();
</script>
</body>
</html>`;

let chromeProc = null;
let savedPng = false;
let savedJson = false;

const server = http.createServer((req, res) => {
  const u = new URL(req.url, 'http://127.0.0.1');
  if (u.pathname === '/' || u.pathname === '/index.html') {
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
    res.end(BAKER_HTML);
    return;
  }
  if (u.pathname.startsWith('/card_icons_src/')) {
    const fPath = path.join(SRC_DIR, path.basename(u.pathname));
    if (fs.existsSync(fPath)) {
      res.writeHead(200, { 'Content-Type': 'application/javascript; charset=utf-8' });
      res.end(fs.readFileSync(fPath));
      return;
    }
    res.writeHead(404); res.end('module not found'); return;
  }
  if (u.pathname.startsWith('/fonts/')) {
    const fPath = path.join(FONTS_DIR, path.basename(u.pathname));
    if (fs.existsSync(fPath)) {
      res.writeHead(200, { 'Content-Type': 'font/ttf' });
      res.end(fs.readFileSync(fPath));
      return;
    }
    res.writeHead(404); res.end('font not found'); return;
  }
  if (u.pathname === '/save-png' && req.method === 'POST') {
    const chunks = []; req.on('data', (d) => chunks.push(d));
    req.on('end', () => {
      const buf = Buffer.concat(chunks);
      fs.writeFileSync(OUT_PNG, buf);
      savedPng = true;
      console.log(`Saved ${OUT_PNG} (${buf.length} bytes)`);
      res.writeHead(200); res.end('ok');
    });
    return;
  }
  if (u.pathname === '/save-json' && req.method === 'POST') {
    const chunks = []; req.on('data', (d) => chunks.push(d));
    req.on('end', () => {
      const buf = Buffer.concat(chunks);
      fs.writeFileSync(OUT_JSON, buf);
      savedJson = true;
      console.log(`Saved ${OUT_JSON} (${buf.length} bytes)`);
      res.writeHead(200); res.end('ok');
    });
    return;
  }
  if (u.pathname === '/save-audit' && req.method === 'POST' && auditOutPath) {
    const chunks = []; req.on('data', (d) => chunks.push(d));
    req.on('end', () => {
      const buf = Buffer.concat(chunks);
      fs.mkdirSync(path.dirname(auditOutPath), { recursive: true });
      fs.writeFileSync(auditOutPath, buf);
      console.log(`Saved audit ${auditOutPath} (${buf.length} bytes)`);
      res.writeHead(200); res.end('ok');
    });
    return;
  }
  if (u.pathname === '/done') {
    res.writeHead(200); res.end('bye');
    setTimeout(() => {
      if (chromeProc) chromeProc.kill();
      server.close();
      process.exit((savedPng && savedJson) ? 0 : 1);
    }, 150);
    return;
  }
  if (u.pathname === '/error') {
    const chunks = []; req.on('data', (d) => chunks.push(d));
    req.on('end', () => {
      console.error('BAKER ERROR:', Buffer.concat(chunks).toString('utf8'));
      res.writeHead(500); res.end('err');
      if (chromeProc) chromeProc.kill();
      server.close();
      process.exit(1);
    });
    return;
  }
  res.writeHead(404); res.end('not found');
});

server.listen(0, '127.0.0.1', () => {
  const port = server.address().port;
  const userDataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'hord-card-icons-baker-'));
  chromeProc = spawn(CHROME_PATH, [
    '--headless=new',
    '--disable-gpu',
    '--no-sandbox',
    '--disable-background-networking',
    '--user-data-dir=' + userDataDir,
    `http://127.0.0.1:${port}/`,
  ], { stdio: 'ignore' });
  setTimeout(() => {
    if (!savedPng || !savedJson) {
      console.error('Timed out waiting for Chrome to bake card_icons.png');
      if (chromeProc) chromeProc.kill();
      server.close();
      process.exit(1);
    }
  }, 30000);
});
