import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const LOVE_ROOT = path.resolve(__dirname, '..');
const ORIGINAL_ROOT = path.resolve(LOVE_ROOT, '..');
const OUT_PATH = path.join(LOVE_ROOT, 'qa_reference', 'orig_heroes_sheet.png');
const CHROME_PATH = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png'
};

const SHEET_HTML = `<!DOCTYPE html>
<html lang="en">
<head><meta charset="UTF-8" /><title>Heroes Reference Sheet</title></head>
<body style="margin:0;background:#0a0c10;">
  <canvas id="game-canvas" width="1280" height="720"></canvas>
  <canvas id="banner-canvas" width="1280" height="720" style="display:none"></canvas>
  <div id="hud" style="display:none"></div>
  <div id="boss-hud" style="display:none"></div>
  <script type="module">
    const { renderHeroModel } = await import('/src/render/heroes/index.js');
    const { drawRolandShockwave } = await import('/src/render/rolandUlt.js');
    const { drawIgnisHeatRing, drawIgnisFlame } = await import('/src/render/ignisUlt.js');
    const { drawKragdorRoar } = await import('/src/render/kragdorUlt.js');
    const { drawKragdorAxes } = await import('/src/render/kragdorAxes.js');
    const gameStateMod = await import('/src/state/gameState.js');
    gameStateMod.gameState.isPaused = true;

    const canvas = document.getElementById('game-canvas');
    const c = canvas.getContext('2d');
    c.fillStyle = '#0a0c10';
    c.fillRect(0, 0, 1280, 720);

    const heroes = ['KNIGHT', 'MAGE', 'ROGUE', 'BARBARIAN', 'ALCHEMIST'];
    const rows = ['IDLE', 'ATTACK', 'ULT'];
    const colW = 1280 / 5;
    const rowH = 720 / 3;

    // Subtle grid
    c.strokeStyle = 'rgba(241, 196, 15, 0.16)';
    c.lineWidth = 1;
    for (let i = 1; i < 5; i++) {
      c.beginPath(); c.moveTo(i * colW, 0); c.lineTo(i * colW, 720); c.stroke();
    }
    for (let j = 1; j < 3; j++) {
      c.beginPath(); c.moveTo(0, j * rowH); c.lineTo(1280, j * rowH); c.stroke();
    }

    for (let col = 0; col < heroes.length; col++) {
      const heroKey = heroes[col];
      for (let row = 0; row < rows.length; row++) {
        const pose = rows[row];
        const cx = col * colW + colW * 0.5;
        const cy = row * rowH + rowH * 0.54;

        c.fillStyle = '#ffd166';
        c.font = 'bold 12px sans-serif';
        c.textAlign = 'center';
        c.fillText(heroKey + ' - ' + pose, cx, row * rowH + 22);

        const state = {
          x: cx,
          y: cy,
          scale: 2.8,
          facing: 1,
          tFrame: 30,
          radius: 14,
          showDorsalAxe: true
        };

        if (pose === 'ATTACK') {
          if (heroKey === 'KNIGHT') { state.isHammerAttacking = true; state.hammerProgress = 0.45; }
          if (heroKey === 'MAGE') { state.staffCastTimer = 10; state.isCasting = true; }
          if (heroKey === 'ROGUE') { state.isSwordAttacking = true; }
          if (heroKey === 'BARBARIAN') {
            state.showDorsalAxe = false;
            state.isAxeOrbiting = true;
            drawKragdorAxes(c, { x: cx, y: cy, axeCount: 2, axeRadius: 68, axeAngle: 0.7, axeScale: 1.5 });
          }
          if (heroKey === 'ALCHEMIST') { state.potionThrowTimer = 10; state.isThrowing = true; }
        } else if (pose === 'ULT') {
          if (heroKey === 'KNIGHT') {
            drawRolandShockwave(c, cx, cy + 14, 9, 76);
            state.dashDuration = 14; state.dashVx = 16; state.dashVy = 0; state.isDashing = true;
          }
          if (heroKey === 'MAGE') {
            drawIgnisHeatRing(c, cx, cy + 16, 12, true);
            drawIgnisFlame(c, cx - 28, cy + 10, 12, 32, 0.2, '#f39c12');
            state.ignisDashDuration = 12; state.ignisDashVx = 15.5; state.ignisDashVy = 0; state.isDashing = true;
          }
          if (heroKey === 'ROGUE') {
            state.invisTimer = 120; state.isPhasing = true;
          }
          if (heroKey === 'BARBARIAN') {
            drawKragdorRoar(c, { x: cx, y: cy, age: 12, radius: 105 });
            state.berserkTimer = 220; state.isBerserk = true;
          }
          if (heroKey === 'ALCHEMIST') {
            state.alchemistSkillTimer = 200; state.isAlchemistSkill = true;
          }
        }

        renderHeroModel(c, heroKey, state);
      }
    }

    const blob = await new Promise((res) => canvas.toBlob(res, 'image/png'));
    await fetch('/save', { method: 'POST', body: blob });
    await fetch('/done', { method: 'POST', body: 'ok' });
  </script>
</body>
</html>`;

let server;
let chromeProc;
const tmpProfile = path.join(LOVE_ROOT, '.chrome-heroes-tmp');
fs.mkdirSync(path.dirname(OUT_PATH), { recursive: true });
fs.mkdirSync(tmpProfile, { recursive: true });

const ready = new Promise((resolve) => {
  let doneRes;
  const donePromise = new Promise((r) => { doneRes = r; });
  server = http.createServer(async (req, res) => {
    const url = new URL(req.url, 'http://127.0.0.1');
    if (url.pathname === '/sheet.html') {
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      res.end(SHEET_HTML);
      return;
    }
    if (url.pathname === '/save') {
      const chunks = [];
      for await (const ch of req) chunks.push(ch);
      fs.writeFileSync(OUT_PATH, Buffer.concat(chunks));
      res.writeHead(200); res.end('ok');
      return;
    }
    if (url.pathname === '/done') {
      res.writeHead(200); res.end('ok');
      doneRes('ok');
      return;
    }
    const filePath = path.resolve(ORIGINAL_ROOT, '.' + decodeURIComponent(url.pathname));
    if (!filePath.startsWith(ORIGINAL_ROOT) || !fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
      res.writeHead(404); res.end('Not found');
      return;
    }
    const ext = path.extname(filePath).toLowerCase();
    res.writeHead(200, { 'Content-Type': MIME_TYPES[ext] || 'application/octet-stream' });
    fs.createReadStream(filePath).pipe(res);
  });
  server.listen(0, '127.0.0.1', () => resolve({ port: server.address().port, donePromise }));
});

const { port, donePromise } = await ready;
try {
  chromeProc = spawn(CHROME_PATH, [
    '--headless=new',
    '--disable-gpu-sandbox',
    '--no-first-run',
    '--no-default-browser-check',
    `--user-data-dir=${tmpProfile}`,
    `http://127.0.0.1:${port}/sheet.html`
  ], { stdio: ['ignore', 'pipe', 'pipe'] });

  const timeout = setTimeout(() => { console.error('Timeout'); process.exit(1); }, 30000);
  await donePromise;
  clearTimeout(timeout);
  console.log('Saved hero reference sheet:', OUT_PATH);
} finally {
  try { chromeProc?.kill(); } catch (_) {}
  try { server?.close(); } catch (_) {}
  try { fs.rmSync(tmpProfile, { recursive: true, force: true }); } catch (_) {}
}
