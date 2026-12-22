import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const LOVE_ROOT = path.resolve(__dirname, '..');
const REF_DIR = path.join(LOVE_ROOT, 'qa_reference');
const CAP_DIR = path.join(LOVE_ROOT, 'qa_captures');
const CMP_DIR = path.join(LOVE_ROOT, 'qa_compare');
const MANIFEST_PATH = path.join(__dirname, 'parity_manifest.json');
const CHROME_PATH = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';
const LOVEC_PATH = 'C:\\src\\love\\lovec.exe';

fs.mkdirSync(CAP_DIR, { recursive: true });
fs.mkdirSync(CMP_DIR, { recursive: true });

function parseCliArgs() {
  const args = process.argv.slice(2);
  let filter = null;
  let only = null;
  let runLove = false;
  let frames = null;
  for (const arg of args) {
    if (arg.startsWith('--filter=')) filter = arg.slice('--filter='.length).toLowerCase();
    else if (arg.startsWith('--only=')) only = new Set(arg.slice('--only='.length).split(',').map((s) => s.trim()).filter(Boolean));
    else if (arg === '--run-love') runLove = true;
    else if (arg.startsWith('--frames=')) frames = Number(arg.slice('--frames='.length)) || null;
  }
  return { filter, only, runLove, frames };
}

function runLoveScenario(item, frames) {
  const args = [
    LOVE_ROOT,
    `--qa=${item.loveScenario}`,
    `--res=${item.width}x${item.height}`,
    '--out=qa_captures'
  ];
  if (frames) args.push(`--frames=${frames}`);
  const res = spawnSync(LOVEC_PATH, args, {
    cwd: LOVE_ROOT,
    encoding: 'utf8',
    timeout: 45000
  });
  return {
    status: res.status ?? 1,
    stdout: (res.stdout || '').trim(),
    stderr: (res.stderr || '').trim()
  };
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

const COMPOSER_HTML = `<!DOCTYPE html>
<html lang="en">
<head><meta charset="utf-8"><title>Hord Slayer Parity Composer</title></head>
<body style="margin:0;background:#07090f;">
<canvas id="cmp"></canvas>
<script>
  function loadImg(url) {
    return new Promise((resolve, reject) => {
      const img = new Image();
      img.onload = () => resolve(img);
      img.onerror = () => reject(new Error('Failed to load ' + url));
      img.src = url + '?t=' + Date.now();
    });
  }

  window.composeBoard = async function(opts) {
    const { leftUrl, rightUrl, w, h, id, label, report } = opts;
    const headerH = 56;
    const dividerW = 4;
    const totalW = w * 2 + dividerW;
    const totalH = headerH + h;

    const canvas = document.getElementById('cmp');
    canvas.width = totalW;
    canvas.height = totalH;
    const ctx = canvas.getContext('2d');

    ctx.fillStyle = '#07090f';
    ctx.fillRect(0, 0, totalW, totalH);

    // Header gradient
    const hGrad = ctx.createLinearGradient(0, 0, totalW, 0);
    hGrad.addColorStop(0, '#0c101b');
    hGrad.addColorStop(0.5, '#121828');
    hGrad.addColorStop(1, '#0c101b');
    ctx.fillStyle = hGrad;
    ctx.fillRect(0, 0, totalW, headerH);

    ctx.fillStyle = '#d4af37';
    ctx.fillRect(0, headerH - 2, totalW, 2);

    const [imgL, imgR] = await Promise.all([loadImg(leftUrl), loadImg(rightUrl)]);
    ctx.drawImage(imgL, 0, headerH, w, h);
    ctx.drawImage(imgR, w + dividerW, headerH, w, h);

    // Gold vertical divider
    ctx.fillStyle = '#d4af37';
    ctx.fillRect(w, headerH, dividerW, h);

    // Compute pixel diff on offscreen canvases
    const cL = document.createElement('canvas');
    cL.width = w; cL.height = h;
    const xL = cL.getContext('2d');
    xL.drawImage(imgL, 0, 0, w, h);
    const dL = xL.getImageData(0, 0, w, h).data;

    const cR = document.createElement('canvas');
    cR.width = w; cR.height = h;
    const xR = cR.getContext('2d');
    xR.drawImage(imgR, 0, 0, w, h);
    const dR = xR.getImageData(0, 0, w, h).data;

    let absSum = 0;
    let sqSum = 0;
    let diffOver10 = 0;
    const totalPx = w * h;
    for (let i = 0; i < dL.length; i += 4) {
      const dr = Math.abs(dL[i] - dR[i]);
      const dg = Math.abs(dL[i + 1] - dR[i + 1]);
      const db = Math.abs(dL[i + 2] - dR[i + 2]);
      const meanPx = (dr + dg + db) / (3 * 255);
      absSum += meanPx;
      sqSum += meanPx * meanPx;
      if (meanPx > 0.10) diffOver10++;
    }
    const maePct = Math.round((absSum / totalPx) * 1000) / 10;
    const rmsePct = Math.round(Math.sqrt(sqSum / totalPx) * 1000) / 10;
    const diffPct = Math.round((diffOver10 / totalPx) * 1000) / 10;

    // Header badges & text
    ctx.textBaseline = 'middle';
    ctx.font = 'bold 12px sans-serif';
    ctx.fillStyle = '#00f5d4';
    ctx.fillText('HTML5 ORIGINAL', 14, 20);

    ctx.fillStyle = '#ffd166';
    const rightBadge = 'LÖVE2D GPU';
    ctx.fillText(rightBadge, totalW - ctx.measureText(rightBadge).width - 14, 20);

    // Center title + telemetry
    ctx.textAlign = 'center';
    ctx.fillStyle = '#f8fafc';
    ctx.font = 'bold 14px sans-serif';
    ctx.fillText(id + ' — ' + label + ' (' + w + 'x' + h + ')', totalW / 2, 18);

    const fpsAvg = report?.fps_avg ?? 0;
    const fpsLow = report?.fps_1pct_low ?? 0;
    const p95 = report?.frame_ms_p95 ?? 0;
    const ok = !!(report?.passed && fpsAvg >= 120);
    ctx.font = '12px sans-serif';
    ctx.fillStyle = ok ? '#2ecc71' : '#ff4757';
    const statusText = (ok ? 'PASS' : 'FAIL') + ' | FPS avg: ' + fpsAvg + ' | 1% low: ' + fpsLow + ' | p95: ' + p95 + 'ms | MAE: ' + maePct + '% | RMSE: ' + rmsePct + '% | Diff>10%: ' + diffPct + '%';
    ctx.fillText(statusText, totalW / 2, 39);
    ctx.textAlign = 'left';

    const dataUrl = canvas.toDataURL('image/png');
    return {
      base64: dataUrl.split(',')[1],
      maePct,
      rmsePct,
      diffPct
    };
  };
</script>
</body>
</html>`;

function startServer() {
  return new Promise((resolve) => {
    const server = http.createServer((req, res) => {
      const url = new URL(req.url, 'http://127.0.0.1');
      const pathname = decodeURIComponent(url.pathname);
      if (pathname === '/compose.html') {
        res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
        res.end(COMPOSER_HTML);
        return;
      }
      let targetPath = null;
      if (pathname.startsWith('/ref/')) {
        targetPath = path.resolve(REF_DIR, pathname.slice('/ref/'.length));
        if (!targetPath.startsWith(REF_DIR)) targetPath = null;
      } else if (pathname.startsWith('/cap/')) {
        targetPath = path.resolve(CAP_DIR, pathname.slice('/cap/'.length));
        if (!targetPath.startsWith(CAP_DIR)) targetPath = null;
      }
      if (!targetPath || !fs.existsSync(targetPath)) {
        res.writeHead(404);
        res.end('Not found');
        return;
      }
      res.writeHead(200, { 'Content-Type': 'image/png' });
      fs.createReadStream(targetPath).pipe(res);
    });
    server.listen(0, '127.0.0.1', () => resolve({ server, port: server.address().port }));
  });
}

const { filter, only, runLove, frames } = parseCliArgs();
const manifest = JSON.parse(fs.readFileSync(MANIFEST_PATH, 'utf8'));
const scenarios = manifest.filter((item) => {
  if (only && !only.has(item.id)) return false;
  if (filter && !item.id.toLowerCase().includes(filter) && !item.group.toLowerCase().includes(filter)) return false;
  return true;
});

if (scenarios.length === 0) {
  console.error('No matching scenarios found.');
  process.exit(1);
}

const loveRuns = new Map();
if (runLove) {
  let idx = 0;
  for (const item of scenarios) {
    idx++;
    const res = runLoveScenario(item, frames);
    loveRuns.set(item.id, res);
    const line = res.stdout || res.stderr || `exit=${res.status}`;
    console.log(`[LOVE ${idx}/${scenarios.length}] ${item.id}: ${line}`);
  }
}

const { server, port } = await startServer();
const tmpProfile = path.join(LOVE_ROOT, '.chrome-cmp-tmp');
fs.mkdirSync(tmpProfile, { recursive: true });

let chromeProc;
let cdp;

const globalTimeout = setTimeout(() => {
  console.error('compare_visuals timed out after 300s');
  process.exit(1);
}, 300000);

try {
  const devtoolsPort = await new Promise((resolve, reject) => {
    chromeProc = spawn(CHROME_PATH, [
      '--headless=new',
      '--remote-debugging-port=0',
      '--disable-gpu-sandbox',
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
  if (!pageTarget?.webSocketDebuggerUrl) throw new Error('No page target found');

  cdp = new CDPClient(pageTarget.webSocketDebuggerUrl);
  await cdp.send('Page.enable');
  await cdp.send('Runtime.enable');
  await cdp.send('Page.navigate', { url: `http://127.0.0.1:${port}/compose.html` });
  await new Promise((r) => setTimeout(r, 250));

  const results = [];
  let allPassed = true;

  for (const item of scenarios) {
    const refPath = path.join(REF_DIR, item.refFile);
    const capPath = path.join(CAP_DIR, item.loveFile);
    const repPath = path.join(CAP_DIR, `${item.loveScenario}_${item.width}x${item.height}_report.json`);

    const hasRef = fs.existsSync(refPath);
    const hasCap = fs.existsSync(capPath);
    const report = fs.existsSync(repPath) ? JSON.parse(fs.readFileSync(repPath, 'utf8')) : null;
    const fpsAvg = report?.fps_avg ?? 0;
    const fpsLow = report?.fps_1pct_low ?? 0;
    const p95 = report?.frame_ms_p95 ?? 0;
    const loveOk = !!(report?.passed && fpsAvg >= 120 && hasCap);

    let metrics = { maePct: null, rmsePct: null, diffPct: null };
    if (hasRef && hasCap) {
      const payload = {
        leftUrl: `http://127.0.0.1:${port}/ref/${encodeURIComponent(item.refFile)}`,
        rightUrl: `http://127.0.0.1:${port}/cap/${encodeURIComponent(item.loveFile)}`,
        w: item.width,
        h: item.height,
        id: item.id,
        label: item.label,
        report
      };
      const evalRes = await cdp.send('Runtime.evaluate', {
        expression: `window.composeBoard(${JSON.stringify(payload)})`,
        awaitPromise: true,
        returnByValue: true
      });
      if (evalRes.exceptionDetails) {
        throw new Error(evalRes.exceptionDetails.exception?.description || 'composeBoard failed');
      }
      const out = evalRes.result.value;
      fs.writeFileSync(path.join(CMP_DIR, item.compareFile), Buffer.from(out.base64, 'base64'));
      metrics = { maePct: out.maePct, rmsePct: out.rmsePct, diffPct: out.diffPct };
    }

    const rowOk = hasRef && loveOk;
    if (!rowOk) allPassed = false;

    results.push({
      id: item.id,
      group: item.group,
      resolution: `${item.width}x${item.height}`,
      hasRef,
      hasCap,
      passed: rowOk,
      fps_avg: fpsAvg,
      fps_1pct_low: fpsLow,
      frame_ms_p95: p95,
      mae_pct: metrics.maePct,
      rmse_pct: metrics.rmsePct,
      diff_over_10_pct: metrics.diffPct,
      compareFile: item.compareFile
    });
  }

  const fpsVals = results.map((r) => r.fps_avg).filter((v) => v > 0);
  const summary = {
    generatedAt: new Date().toISOString(),
    total: results.length,
    passedCount: results.filter((r) => r.passed).length,
    failedCount: results.filter((r) => !r.passed).length,
    minFps: fpsVals.length ? Math.min(...fpsVals) : 0,
    avgFps: fpsVals.length ? Math.round((fpsVals.reduce((a, b) => a + b, 0) / fpsVals.length) * 10) / 10 : 0,
    maxFps: fpsVals.length ? Math.max(...fpsVals) : 0,
    results
  };

  fs.writeFileSync(path.join(CMP_DIR, 'compare_summary.json'), JSON.stringify(summary, null, 2));

  console.log('\n=== PARITY COMPARISON SUMMARY ===');
  for (const r of results) {
    console.log(
      `${r.passed ? 'PASS' : 'FAIL'} | ${r.id.padEnd(30)} | ${r.resolution.padEnd(9)} | FPS ${String(r.fps_avg).padStart(5)} (1% ${String(r.fps_1pct_low).padStart(5)}) | MAE ${String(r.mae_pct).padStart(5)}% | Diff>10% ${String(r.diff_over_10_pct).padStart(5)}%`
    );
  }
  console.log(`\nTotal: ${summary.passedCount}/${summary.total} passed | Min FPS: ${summary.minFps} | Avg FPS: ${summary.avgFps} | Max FPS: ${summary.maxFps}`);

  if (!allPassed) process.exitCode = 1;
} finally {
  clearTimeout(globalTimeout);
  cdp?.close();
  try { chromeProc?.kill(); } catch (_) {}
  try { server?.close(); } catch (_) {}
  try { fs.rmSync(tmpProfile, { recursive: true, force: true }); } catch (_) {}
}
