import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const LOVE_ROOT = path.resolve(__dirname, '..');
const ORIGINAL_ROOT = path.resolve(LOVE_ROOT, '..');
const INDEX_HTML_PATH = path.join(ORIGINAL_ROOT, 'index.html');
const OUT_PATH = path.join(LOVE_ROOT, 'assets', 'images', 'death_skull.png');
const CHROME_PATH = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';

const indexHtml = fs.readFileSync(INDEX_HTML_PATH, 'utf8');
const svgMatch = indexHtml.match(/<svg[^>]*class="death-sigil-icon"[\s\S]*?<\/svg>/i);
if (!svgMatch) {
  throw new Error('Could not find <svg class="death-sigil-icon"> in index.html');
}
const rawSvg = svgMatch[0]
  .replace(/class="death-sigil-icon"/i, 'width="364" height="364"');

const HTML = `<!DOCTYPE html>
<html lang="en">
<head><meta charset="UTF-8" /><title>Death Skull Baker</title></head>
<body style="margin:0;background:transparent;">
<canvas id="c" width="512" height="512"></canvas>
<script>
(async () => {
  try {
    const svg = ${JSON.stringify(rawSvg)};
    const blob = new Blob([svg], { type: 'image/svg+xml;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const img = new Image();
    img.width = 364;
    img.height = 364;
    await new Promise((res, rej) => {
      img.onload = res;
      img.onerror = (e) => rej(new Error('SVG image failed to load'));
      img.src = url;
    });
    const c = document.getElementById('c');
    const ctx = c.getContext('2d');
    ctx.clearRect(0, 0, 512, 512);
    // Match HTML5 CSS volumetric crimson drop-shadows:
    // drop-shadow(0 0 18px rgba(255,71,87,0.75)) drop-shadow(0 0 38px rgba(192,57,43,0.85))
    // Baked at 512px with 364px inner skull (74px padding on all sides so glow never clips).
    ctx.save();
    ctx.filter = 'drop-shadow(0px 0px 18px rgba(255, 71, 87, 0.75)) drop-shadow(0px 0px 38px rgba(192, 57, 43, 0.85))';
    ctx.drawImage(img, 74, 74, 364, 364);
    ctx.restore();
    // Crisp top pass matching HTML5 foreground skull sharpness
    ctx.drawImage(img, 74, 74, 364, 364);
    URL.revokeObjectURL(url);
    const pngBlob = await new Promise((res) => c.toBlob(res, 'image/png'));
    const buf = await pngBlob.arrayBuffer();
    await fetch('/save', { method: 'POST', body: buf });
    await fetch('/done', { method: 'POST' });
  } catch (err) {
    await fetch('/error', { method: 'POST', body: String(err && err.stack || err) });
  }
})();
</script>
</body>
</html>`;

let saved = false;
let chromeProc = null;
const server = http.createServer((req, res) => {
  if (req.url === '/' || req.url === '/index.html') {
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
    res.end(HTML);
    return;
  }
  if (req.url === '/save' && req.method === 'POST') {
    const chunks = [];
    req.on('data', (d) => chunks.push(d));
    req.on('end', () => {
      const buf = Buffer.concat(chunks);
      fs.mkdirSync(path.dirname(OUT_PATH), { recursive: true });
      fs.writeFileSync(OUT_PATH, buf);
      saved = true;
      console.log('Saved ' + OUT_PATH + ' (' + buf.length + ' bytes)');
      res.writeHead(200);
      res.end('ok');
    });
    return;
  }
  if (req.url === '/done') {
    res.writeHead(200);
    res.end('bye');
    setTimeout(() => {
      if (chromeProc) chromeProc.kill();
      server.close();
      process.exit(saved ? 0 : 1);
    }, 150);
    return;
  }
  if (req.url === '/error') {
    const chunks = [];
    req.on('data', (d) => chunks.push(d));
    req.on('end', () => {
      console.error('BAKER ERROR:', Buffer.concat(chunks).toString('utf8'));
      res.writeHead(500);
      res.end('err');
      if (chromeProc) chromeProc.kill();
      server.close();
      process.exit(1);
    });
    return;
  }
  res.writeHead(404);
  res.end('not found');
});

server.listen(0, '127.0.0.1', () => {
  const port = server.address().port;
  const userDataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'hord-skull-baker-'));
  const args = [
    '--headless=new',
    '--disable-gpu',
    '--no-sandbox',
    '--disable-background-networking',
    '--user-data-dir=' + userDataDir,
    'http://127.0.0.1:' + port + '/',
  ];
  chromeProc = spawn(CHROME_PATH, args, { stdio: 'ignore' });
  setTimeout(() => {
    if (!saved) {
      console.error('Timed out waiting for Chrome to bake death_skull.png');
      if (chromeProc) chromeProc.kill();
      server.close();
      process.exit(1);
    }
  }, 20000);
});
