// Hord Slayer — Card Icons Review: Batch 1 Targeted Revisions (4 weapons × 3 variations V1/V2/V3 = 12 icons)
// Locked from Batch 1: 01C, 02B, 04C, 05B, 06B, 07B, 11B
// Revising: 03 axe_radius, 08 sword_extra, 09 sword_speed, 10 hammer_crush
// Safe frame: centered at (0,0) in 192x192 cell, all art strictly within [-78, +78].

export const BATCH1_REV_META = [
  {
    index: 3,
    id: 'axe_radius',
    prevFile: 'axe_radius_B.png',
    prevLabel: '3B ANTERIOR',
    title: 'Gume Pesado',
    badge: 'Machado',
    rarity: 'card-rare',
    desc: 'Aumenta o alcance e o dano dos machados. No limite, só dano.',
    captionV1: 'Anel tracejado base → chevrons → onda larga de alcance',
    captionV2: 'Machado 3B longo com varredura dupla de 180°',
    captionV3: 'Gume 3B rompendo o anel + projeção fantasma de alcance',
  },
  {
    index: 8,
    id: 'sword_extra',
    prevFile: 'sword_extra_B.png',
    prevLabel: '8B ANTERIOR',
    title: 'Lâmina Adicional',
    badge: 'Lâminas',
    rarity: 'card-rare',
    desc: 'Lança uma espada adicional a cada ataque.',
    captionV1: 'Adaga completa do Kael (prata/violeta/obsidiana) + 2 ecos',
    captionV2: 'Adaga espectral chanfrada do Kael (kael.lua) + 2 ecos',
    captionV3: 'Lâmina-chevron de combate do Kael (projétil) + 2 ecos',
  },
  {
    index: 9,
    id: 'sword_speed',
    prevFile: 'sword_speed_B.png',
    prevLabel: '9B ANTERIOR',
    title: 'Gume Astral',
    badge: 'Lâminas',
    rarity: 'card-rare',
    desc: 'Aumenta a velocidade de voo e o dano das espadas.',
    captionV1: 'Adaga completa do Kael em estocada ametista → ciano',
    captionV2: 'Adaga espectral chanfrada do Kael rasgando o vácuo',
    captionV3: 'Lâmina-chevron supersônica do Kael com rastro diagonal',
  },
  {
    index: 10,
    id: 'hammer_crush',
    prevFile: 'hammer_crush_B.png',
    prevLabel: '10B ANTERIOR',
    title: 'Fenda Sísmica',
    badge: 'Martelo',
    rarity: 'card-rare',
    desc: 'Aumenta o alcance e o dano dos golpes do martelo.',
    captionV1: 'Martelo de Roland na base + leque frontal de fissuras brancas',
    captionV2: 'Postura 10B (Roland cravando) + teia branca no solo',
    captionV3: 'Impacto diagonal 3/4 + cone de fissuras brancas rasgando',
  },
];

const TAU = Math.PI * 2;
const INK_SOFT = '#0f1421';
const IVORY = '#fff6df';

function rgba(hex, a = 1) {
  const h = hex.replace('#', '');
  const r = parseInt(h.slice(0, 2), 16);
  const g = parseInt(h.slice(2, 4), 16);
  const b = parseInt(h.slice(4, 6), 16);
  return `rgba(${r},${g},${b},${a})`;
}

function polyPath(ctx, pts) {
  ctx.beginPath();
  ctx.moveTo(pts[0][0], pts[0][1]);
  for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0], pts[i][1]);
  ctx.closePath();
}

function fillPoly(ctx, pts, fill) {
  polyPath(ctx, pts);
  ctx.fillStyle = fill;
  ctx.fill();
}

function poly(ctx, pts, fill, stroke = null, lw = 2) {
  polyPath(ctx, pts);
  if (fill) { ctx.fillStyle = fill; ctx.fill(); }
  if (stroke && lw > 0) { ctx.strokeStyle = stroke; ctx.lineWidth = lw; ctx.stroke(); }
}

function line(ctx, x1, y1, x2, y2, stroke, lw = 2) {
  ctx.beginPath();
  ctx.moveTo(x1, y1);
  ctx.lineTo(x2, y2);
  ctx.strokeStyle = stroke;
  ctx.lineWidth = lw;
  ctx.stroke();
}

function diamond(ctx, x, y, rx, ry, fill, stroke = null, lw = 1.6) {
  poly(ctx, [[x, y - ry], [x + rx, y], [x, y + ry], [x - rx, y]], fill, stroke, lw);
}

function star4(ctx, x, y, ro, ri, fill, stroke = null, lw = 1.5) {
  const pts = [];
  for (let i = 0; i < 8; i++) {
    const a = -Math.PI / 2 + i * (Math.PI / 4);
    const r = i % 2 === 0 ? ro : ri;
    pts.push([x + Math.cos(a) * r, y + Math.sin(a) * r]);
  }
  poly(ctx, pts, fill, stroke, lw);
}

function arcStroke(ctx, x, y, r, a0, a1, stroke, lw = 2.5, ccw = false) {
  ctx.beginPath();
  ctx.arc(x, y, r, a0, a1, ccw);
  ctx.strokeStyle = stroke;
  ctx.lineWidth = lw;
  ctx.stroke();
}

// ============================================================
// 3B EXECUTIONER BEARDED AXE SKIN (preserved per user request)
// ============================================================
function drawAxe3BSkin(ctx, sc = 1, rot = 0, longHandle = false) {
  ctx.save();
  ctx.rotate(rot);
  ctx.scale(sc, sc);
  const bot = longHandle ? 70 : 58;
  // Thick ash grip
  poly(ctx, [[-13, -52], [1, -52], [3, bot], [-13, bot]], '#4a3123', INK_SOFT, 2.2);
  fillPoly(ctx, [[-11.5, -50], [-5.5, -50], [-4.5, bot - 2], [-11.5, bot - 2]], '#85583d');
  poly(ctx, [[-15, bot - 24], [3, bot - 27], [3, bot - 19], [-15, bot - 16]], '#94a3b8', INK_SOFT, 1.6);
  poly(ctx, [[-15, bot - 11], [3, bot - 14], [3, bot - 6], [-15, bot - 3]], '#94a3b8', INK_SOFT, 1.6);

  // Massive bearded cleaver head (exact 3B look)
  ctx.beginPath();
  ctx.moveTo(0, -44);
  ctx.quadraticCurveTo(28, -48, 48, -58);
  ctx.quadraticCurveTo(74, -12, 46, 36);
  ctx.lineTo(36, 28);
  ctx.lineTo(40, 40);
  ctx.quadraticCurveTo(18, 18, 0, 6);
  ctx.closePath();
  ctx.fillStyle = '#3c4d63';
  ctx.fill();
  ctx.strokeStyle = INK_SOFT;
  ctx.lineWidth = 2.4;
  ctx.stroke();

  // Hammered flat bevel planes
  fillPoly(ctx, [[3, -38], [36, -47], [32, -12], [3, -14]], '#7c8ea3');
  fillPoly(ctx, [[3, -12], [32, -10], [26, 16], [3, 2]], '#4d6078');
  poly(ctx, [[16, -45], [22, -39], [27, -47]], '#0d1322');

  // Glowing ember-gold honed blade edge
  ctx.beginPath();
  ctx.moveTo(38, -52);
  ctx.lineTo(48, -58);
  ctx.quadraticCurveTo(74, -12, 46, 36);
  ctx.lineTo(36, 28);
  ctx.lineTo(40, 40);
  ctx.lineTo(30, 31);
  ctx.quadraticCurveTo(54, -10, 38, -52);
  ctx.closePath();
  ctx.fillStyle = '#e67e22';
  ctx.fill();
  ctx.beginPath();
  ctx.moveTo(46, -55);
  ctx.quadraticCurveTo(70, -12, 45, 34);
  ctx.strokeStyle = IVORY;
  ctx.lineWidth = 3.0;
  ctx.stroke();

  // Heavy iron socket strap & gold rivets
  poly(ctx, [[-17, -48], [6, -48], [6, 10], [-17, 10]], '#273447', INK_SOFT, 2.2);
  fillPoly(ctx, [[-15, -46], [-7, -46], [-7, 8], [-15, 8]], '#64748b');
  for (const ry of [-36, -18, 0]) {
    diamond(ctx, -5, ry, 3.8, 3.8, '#fbbf24', INK_SOFT, 1.3);
  }
  ctx.restore();
}

// ============================================================
// KAEL'S ACTUAL DAGGERS (kael.lua + hazardsRenderer.lua — ZERO gold!)
// ============================================================
// Variant 1: Complete Kael assassin dagger (obsidian/purple/silver, diamond pommel w/ purple gem)
function drawKaelFullDagger(ctx, sc = 1, rot = 0, ghostMode = null) {
  ctx.save();
  ctx.rotate(rot);
  ctx.scale(sc, sc);
  if (ghostMode) {
    const { fill, stroke } = ghostMode;
    poly(ctx, [[0, -64], [11.5, -34], [13.5, 16], [0, 10], [-13.5, 16], [-11.5, -34]], fill, stroke, 2.0);
    poly(ctx, [[-21, 14], [21, 14], [13, 21], [-13, 21]], fill, stroke, 1.8);
    poly(ctx, [[-4.2, 21], [4.2, 21], [4.2, 44], [-4.2, 44]], fill, stroke, 1.5);
    diamond(ctx, 0, 52, 6.5, 7.5, fill, stroke, 1.5);
    ctx.restore();
    return;
  }
  // Notched-base shadow-assassin blade (obsidian-steel + royal violet edge + white core)
  poly(ctx, [[0, -66], [12, -32], [14, 16], [0, 9], [-14, 16], [-12, -32]], '#3b245c', INK_SOFT, 2.2);
  // Left lit silver-lavender bevel
  fillPoly(ctx, [[0, -62], [0, 7], [-12, 13], [-10, -31]], '#cbd5e1');
  // Right royal amethyst edge bevel
  fillPoly(ctx, [[0, -62], [10, -31], [12, 13], [0, 7]], '#9333ea');
  // Razor white inner wedge
  fillPoly(ctx, [[0, -56], [4.5, -24], [0, 4], [-4.5, -24]], '#f3e8ff');
  line(ctx, 0, -60, 0, 6, '#ffffff', 1.8);
  // Subtle vacuum cyan edge glint
  line(ctx, -10.5, -30, -12, 9, '#38bdf8', 1.6);
  // Angular silver trapezoidal crossguard (zero gold!)
  poly(ctx, [[-23, 13], [23, 13], [14, 21], [-14, 21]], '#64748b', INK_SOFT, 2.0);
  fillPoly(ctx, [[-20, 14.5], [20, 14.5], [14, 17.5], [-14, 17.5]], '#f8fafc');
  // Obsidian leather grip with diagonal silver crisscross wraps
  poly(ctx, [[-4.8, 21], [4.8, 21], [4.8, 45], [-4.8, 45]], '#11121c', INK_SOFT, 2.0);
  line(ctx, -4.5, 25, 4.5, 29, '#cbd5e1', 1.6);
  line(ctx, 4.5, 25, -4.5, 29, '#64748b', 1.2);
  line(ctx, -4.5, 34, 4.5, 38, '#cbd5e1', 1.6);
  line(ctx, 4.5, 34, -4.5, 38, '#64748b', 1.2);
  // Silver diamond pommel with glowing purple gem (kael.lua:272-281)
  diamond(ctx, 0, 52, 9.5, 9.5, '#cbd5e1', INK_SOFT, 2.0);
  diamond(ctx, 0, 52, 5.2, 5.2, '#a855f7');
  diamond(ctx, -1, 51, 2.2, 2.2, '#ffffff');
  ctx.restore();
}

// Variant 2: Kael's fierce notched wide-base spectral dagger (kael.lua:549-564)
function drawKaelEnergyDagger(ctx, sc = 1, rot = 0, ghostMode = null) {
  ctx.save();
  ctx.rotate(rot);
  ctx.scale(sc, sc);
  if (ghostMode) {
    const { fill, stroke } = ghostMode;
    poly(ctx, [[0, -64], [15, 14], [0, 6], [-15, 14]], fill, stroke, 2.0);
    poly(ctx, [[-17, 15], [17, 15], [14, 21], [-14, 21]], fill, stroke, 1.8);
    poly(ctx, [[-3.8, 21], [3.8, 21], [3.8, 42], [-3.8, 42]], fill, stroke, 1.5);
    ctx.restore();
    return;
  }
  // Wide notched energy blade (#c084fc / #a855f7 / white wedge core)
  poly(ctx, [[0, -66], [16, 15], [0, 6], [-16, 15]], '#7c3aed', '#f3e8ff', 1.8);
  fillPoly(ctx, [[0, -64], [13.5, 12], [0, 5], [-13.5, 12]], '#c084fc');
  // Blazing white inner wedge (kael.lua:559-564)
  fillPoly(ctx, [[0, -56], [8.5, 8], [0, 3], [-8.5, 8]], '#f3e8ff');
  fillPoly(ctx, [[0, -48], [4.5, 4], [0, 1], [-4.5, 4]], '#ffffff');
  // Narrow crisp cyan rim on leading side
  line(ctx, -1, -64, -14.5, 12, '#38bdf8', 1.8);
  // Crisp narrow silver bar guard
  poly(ctx, [[-19, 14], [19, 14], [17, 21], [-17, 21]], '#cbd5e1', INK_SOFT, 1.9);
  fillPoly(ctx, [[-18, 15], [18, 15], [17, 17.5], [-18, 17.5]], '#ffffff');
  // Short obsidian grip + tiny purple core pommel
  poly(ctx, [[-4.2, 21], [4.2, 21], [4.2, 43], [-4.2, 43]], '#0c0f17', INK_SOFT, 1.9);
  line(ctx, -4, 28, 4, 25, '#94a3b8', 1.5);
  line(ctx, -4, 36, 4, 33, '#94a3b8', 1.5);
  diamond(ctx, 0, 48, 6.5, 6.5, '#cbd5e1', INK_SOFT, 1.6);
  diamond(ctx, 0, 48, 3.2, 3.2, '#c084fc');
  ctx.restore();
}

// Variant 3: Kael's thrown combat chevron blade (hazardsRenderer.lua:1180-1215)
function drawKaelChevronBlade(ctx, sc = 1, rot = 0, ghostMode = null) {
  ctx.save();
  ctx.rotate(rot);
  ctx.scale(sc, sc);
  if (ghostMode) {
    const { fill, stroke } = ghostMode;
    poly(ctx, [[0, -64], [22, 12], [0, -2], [-22, 12]], fill, stroke, 2.0);
    poly(ctx, [[-4, 2], [4, 2], [4, 38], [-4, 38]], fill, stroke, 1.5);
    ctx.restore();
    return;
  }
  // Outer translucent energy halo chevron
  poly(ctx, [[0, -68], [26, 18], [0, 0], [-26, 18]], rgba('#a855f7', 0.48), '#38bdf8', 1.5);
  // Core barbed royal-violet chevron body
  poly(ctx, [[0, -62], [20, 14], [0, -2], [-20, 14]], '#7c3aed', '#f3e8ff', 1.8);
  fillPoly(ctx, [[0, -58], [0, -3], [-16, 10]], '#c084fc');
  fillPoly(ctx, [[0, -58], [16, 10], [0, -3]], '#9333ea');
  // Blazing white center core bar
  fillPoly(ctx, [[0, -48], [4, -10], [0, -4], [-4, -10]], '#ffffff');
  // Sleek silver collar + obsidian grip stub
  poly(ctx, [[-9, 4], [9, 4], [6, 12], [-6, 12]], '#cbd5e1', INK_SOFT, 1.8);
  poly(ctx, [[-3.8, 12], [3.8, 12], [3.8, 40], [-3.8, 40]], '#11121c', INK_SOFT, 1.8);
  line(ctx, -3.5, 22, 3.5, 19, '#cbd5e1', 1.5);
  line(ctx, -3.5, 31, 3.5, 28, '#cbd5e1', 1.5);
  diamond(ctx, 0, 44, 6, 6, '#38bdf8', INK_SOFT, 1.5);
  diamond(ctx, 0, 44, 2.8, 2.8, '#ffffff');
  ctx.restore();
}

// ============================================================
// SIR ROLAND'S EXACT HOLY HAMMER (roland.lua:43-134, Option B editorial cel-shaded)
// ============================================================
function drawRolandEditorialHammer(ctx, sc = 1, rot = 0) {
  ctx.save();
  ctx.rotate(rot);
  ctx.scale(sc, sc);
  // Dark wood handle with diagonal leather wraps
  poly(ctx, [[-5.2, -16], [5.2, -16], [6.2, 54], [-6.2, 54]], '#3d271d', INK_SOFT, 2.1);
  fillPoly(ctx, [[-4.4, -14], [-0.4, -14], [-0.4, 52], [-5.2, 52]], '#754c34');
  for (const yy of [16, 28, 40]) {
    line(ctx, -5.5, yy, 5.5, yy + 4.5, '#1e130c', 2.4);
    line(ctx, -4.5, yy + 1, 4.5, yy + 5.5, '#b38b5a', 1.2);
  }
  // Collar & pommel
  poly(ctx, [[-11, -18], [11, -18], [11, -11], [-11, -11]], '#f1c40f', INK_SOFT, 1.8);
  fillPoly(ctx, [[-9, -17], [4, -17], [4, -14], [-9, -14]], '#ffeaa7');
  poly(ctx, [[-9, 50], [9, 50], [6, 60], [-6, 60]], '#57606f', INK_SOFT, 1.8);
  fillPoly(ctx, [[-6, 54], [6, 54], [4.5, 58.5], [-4.5, 58.5]], '#f1c40f');

  // Rectangular steel head block (exact roland.lua proportions)
  const cy = -32;
  poly(ctx, [[-29, cy - 17], [29, cy - 17], [29, cy + 17], [-29, cy + 17]], '#57606f', INK_SOFT, 2.2);
  // Top lit bevel + bottom deep shadow bevel
  fillPoly(ctx, [[-28, cy - 16], [28, cy - 16], [26, cy - 7], [-26, cy - 7]], '#8395a7');
  fillPoly(ctx, [[-28, cy + 6], [28, cy + 6], [28, cy + 16], [-28, cy + 16]], '#26303e');
  line(ctx, -26, cy - 15.5, 26, cy - 15.5, '#ffffff', 1.8);

  // Chamfered trapezoidal side striking caps outlined in gold
  for (const dir of [-1, 1]) {
    poly(ctx, [
      [dir * 27, cy - 15], [dir * 38, cy - 9], [dir * 38, cy + 9], [dir * 27, cy + 15],
    ], dir === -1 ? '#64748b' : '#3a4656', '#f1c40f', 2.0);
    line(ctx, dir * 31, cy - 7, dir * 34, cy - 3, '#ffeaa7', 1.6);
  }

  // Twin horizontal gold reinforcement bands + central vertical gold bar
  fillPoly(ctx, [[-31, cy - 11.5], [31, cy - 11.5], [31, cy - 5.5], [-31, cy - 5.5]], '#f1c40f');
  fillPoly(ctx, [[-31, cy - 11.5], [31, cy - 11.5], [31, cy - 9.2], [-31, cy - 9.2]], '#ffeaa7');
  fillPoly(ctx, [[-31, cy + 4.5], [31, cy + 4.5], [31, cy + 10.5], [-31, cy + 10.5]], '#d49a1d');
  fillPoly(ctx, [[-31, cy + 4.5], [31, cy + 4.5], [31, cy + 6.8], [-31, cy + 6.8]], '#ffeaa7');
  fillPoly(ctx, [[-6.5, cy - 17], [6.5, cy - 17], [6.5, cy + 17], [-6.5, cy + 17]], '#f1c40f');
  fillPoly(ctx, [[-4.5, cy - 16], [0.5, cy - 16], [0.5, cy + 16], [-4.5, cy + 16]], '#ffeaa7');

  // Center Holy Cross glowing white/gold
  fillPoly(ctx, [[-2.6, cy - 10], [2.6, cy - 10], [2.6, cy + 10], [-2.6, cy + 10]], '#1e293b');
  fillPoly(ctx, [[-9.5, cy - 2.6], [9.5, cy - 2.6], [9.5, cy + 2.6], [-9.5, cy + 2.6]], '#1e293b');
  line(ctx, 0, cy - 8, 0, cy + 8, '#ffffff', 2.8);
  line(ctx, -7, cy, 7, cy, '#ffffff', 2.8);

  // Triangular steel top spike
  poly(ctx, [[-9, cy - 17], [0, cy - 33], [9, cy - 17]], '#8395a7', INK_SOFT, 2.0);
  fillPoly(ctx, [[-6, cy - 18], [0, cy - 30], [0, cy - 18]], '#f1f5f9');
  ctx.restore();
}

// ============================================================
// SIR ROLAND'S ACTUAL GROUND FISSURES (groundCracks.lua:142-416) — PURE WHITE!
// ============================================================
function makePrng(seed) {
  let s = seed;
  return () => {
    s += 17.13;
    const x = Math.sin(s) * 10000;
    return x - Math.floor(x);
  };
}

function drawRolandPureWhiteFissures(ctx, opts = {}) {
  const {
    cx = 0,
    cy = 0,
    baseAngle = -Math.PI / 2,
    fanSpread = 1.85,
    trunkCount = 7,
    reachLen = 78,
    baseWidth = 4.0,
    epiRadius = 24,
    epiCount = 6,
    seed = 42,
  } = opts;
  const rnd = makePrng(seed);
  const primaries = [];
  const secondaries = [];
  const crossLinks = [];
  const epicenters = [];

  for (let t = 0; t < trunkCount; t++) {
    const rel = trunkCount > 1 ? t / (trunkCount - 1) - 0.5 : 0;
    const ang = baseAngle + rel * fanSpread + (rnd() - 0.5) * 0.14;
    const centerMul = 1 - Math.abs(rel) * 0.24;
    const len = reachLen * centerMul * (0.86 + rnd() * 0.22);
    const segs = 4;
    const nodes = [{ x: cx, y: cy, w: baseWidth }];
    const dx = Math.cos(ang), dy = Math.sin(ang);
    const px = -dy, py = dx;
    let perp = 0;
    for (let n = 1; n <= segs; n++) {
      const p = n / segs;
      const dist = len * p;
      const zig = n % 2 === 0 ? 1 : -1;
      perp += zig * (4.2 + rnd() * 5.0) * (1 - p * 0.28);
      nodes.push({
        x: cx + dx * dist + px * perp,
        y: cy + dy * dist + py * perp,
        w: Math.max(1.2, baseWidth * (1 - p * 0.68)),
      });
    }
    primaries.push(nodes);

    // Sharp secondary side branch forking off primary trunk
    const bOrig = nodes[1 + Math.floor(rnd() * 2)];
    const bSign = rnd() > 0.5 ? 1 : -1;
    const bAng = ang + bSign * (0.48 + rnd() * 0.32);
    const bLen = len * (0.30 + rnd() * 0.20);
    const bx = Math.cos(bAng), by = Math.sin(bAng);
    const bpx = -by, bpy = bx;
    secondaries.push([
      { x: bOrig.x, y: bOrig.y, w: Math.max(1.8, bOrig.w * 0.72) },
      { x: bOrig.x + bx * bLen * 0.52 + bpx * (bSign * 3.2), y: bOrig.y + by * bLen * 0.52 + bpy * (bSign * 3.2), w: 1.5 },
      { x: bOrig.x + bx * bLen, y: bOrig.y + by * bLen, w: 1.0 },
    ]);
  }

  // Angular cross-links bridging adjacent primary trunks (groundCracks.lua:251-267)
  for (let t = 0; t < primaries.length - 1; t++) {
    if (rnd() > 0.28) {
      const pA = primaries[t][1 + (t % 2)];
      const pB = primaries[t + 1][2 - (t % 2)];
      const mx = (pA.x + pB.x) * 0.5 + (rnd() - 0.5) * 5;
      const my = (pA.y + pB.y) * 0.5 + (rnd() - 0.5) * 5;
      crossLinks.push([pA, { x: mx, y: my }, pB]);
    }
  }

  // Epicenter spider burst radiating around slam point
  for (let m = 0; m < epiCount; m++) {
    const a = baseAngle + Math.PI * 0.4 + (m / epiCount) * TAU;
    const l = epiRadius * (0.72 + rnd() * 0.45);
    const ddx = Math.cos(a), ddy = Math.sin(a);
    const ppx = -ddy, ppy = ddx;
    epicenters.push([
      { x: cx, y: cy, w: baseWidth * 0.72 },
      { x: cx + ddx * l * 0.5 + ppx * ((m % 2 === 0 ? 1 : -1) * 3), y: cy + ddy * l * 0.5 + ppy * ((m % 2 === 0 ? 1 : -1) * 3), w: 2.0 },
      { x: cx + ddx * l, y: cy + ddy * l, w: 1.2 },
    ]);
  }

  ctx.save();
  ctx.lineCap = 'round';
  ctx.lineJoin = 'miter';

  // Subtle dark carved trench under-stroke for high-contrast depth
  const drawGroup = (groups, col, wAdd = 0, wMul = 1) => {
    ctx.strokeStyle = col;
    for (const nodes of groups) {
      for (let i = 0; i < nodes.length - 1; i++) {
        const a = nodes[i], b = nodes[i + 1];
        ctx.lineWidth = Math.max(0.9, (a.w || 1.6) * wMul + wAdd);
        ctx.beginPath();
        ctx.moveTo(a.x, a.y);
        ctx.lineTo(b.x, b.y);
        ctx.stroke();
      }
    }
  };

  drawGroup(primaries, '#090d16', 2.4, 1);
  drawGroup(epicenters, '#090d16', 2.0, 1);

  // Secondary forks & cross-links in crisp cool-white/silver (#cbd5e1)
  drawGroup(crossLinks, rgba('#cbd5e1', 0.85), 0, 1.0);
  drawGroup(secondaries, '#e2e8f0', 0, 0.95);
  // Primary fracture trunks & epicenter spider-burst in PURE WHITE (#ffffff)
  drawGroup(epicenters, '#ffffff', 0, 1.0);
  drawGroup(primaries, '#ffffff', 0, 1.0);

  // Sharp white impact node spark
  ctx.fillStyle = '#ffffff';
  ctx.beginPath();
  ctx.arc(cx, cy, baseWidth * 1.15, 0, TAU);
  ctx.fill();
  ctx.restore();
}

// ============================================================
// ALL 4 TARGETED REVISIONS × 3 VARIATIONS (V1 / V2 / V3)
// ============================================================
export const DRAWERS_BATCH1_REV = {
  // ----------------------------------------------------------
  // #03 axe_radius — Gume Pesado (keep 3B axe skin, clearly show EXPANDED REACH)
  // ----------------------------------------------------------
  axe_radius: {
    // V1: Dashed inner base ring -> 2 crisp gold expansion chevrons (>>) -> wide sweeping outer arc
    V1(ctx) {
      // Subtle dashed base radius ring (old reach)
      ctx.save();
      ctx.setLineDash([5, 5]);
      arcStroke(ctx, -18, 0, 32, -1.1, 1.1, rgba('#94a3b8', 0.68), 2.2);
      ctx.restore();

      // 2 crisp gold expansion chevrons pointing outward (>>)
      for (const [ox, col] of [[24, '#d97706'], [38, '#ffd166']]) {
        poly(ctx, [[ox, -14], [ox + 13, 0], [ox, 14], [ox + 5, 0]], col, INK_SOFT, 1.4);
      }
      // Bold sweeping outer golden-ivory cleave arc (new expanded reach!)
      ctx.beginPath();
      ctx.moveTo(42, -62);
      ctx.quadraticCurveTo(80, -4, 40, 62);
      ctx.quadraticCurveTo(64, -2, 42, -62);
      ctx.closePath();
      ctx.fillStyle = '#f59e0b';
      ctx.fill();
      ctx.beginPath();
      ctx.moveTo(46, -56);
      ctx.quadraticCurveTo(73, -4, 44, 56);
      ctx.strokeStyle = IVORY;
      ctx.lineWidth = 2.6;
      ctx.stroke();

      // Small upper/lower reach tick arrows
      poly(ctx, [[28, -56], [42, -64], [38, -49]], '#ffd166');
      poly(ctx, [[28, 56], [42, 64], [38, 49]], '#ffd166');

      // Exact 3B bearded executioner axe shifted left cleanly
      ctx.save();
      ctx.translate(-26, 2);
      drawAxe3BSkin(ctx, 0.78, 0, false);
      ctx.restore();
    },

    // V2: Long-reach 3B axe sweeping a dramatic wide 180° double-layered outer cutting swath
    V2(ctx) {
      // Wide outer sweeping 180° radius band (top -> right -> bottom)
      ctx.beginPath();
      ctx.arc(-10, 0, 66, -Math.PI * 0.56, Math.PI * 0.56);
      ctx.arc(-10, 0, 50, Math.PI * 0.56, -Math.PI * 0.56, true);
      ctx.closePath();
      ctx.fillStyle = rgba('#d97706', 0.42);
      ctx.fill();
      // Razor bright outer swing arc
      arcStroke(ctx, -10, 0, 66, -Math.PI * 0.56, Math.PI * 0.56, '#ffd166', 4.0);
      arcStroke(ctx, -10, 0, 66, -Math.PI * 0.46, Math.PI * 0.46, IVORY, 2.0);
      // Inner reference ring (showing how much further it reaches!)
      ctx.save();
      ctx.setLineDash([4, 5]);
      arcStroke(ctx, -10, 0, 32, -Math.PI * 0.52, Math.PI * 0.52, rgba('#cbd5e1', 0.55), 1.8);
      ctx.restore();
      // Crisp outward measurement line at mid-arc
      line(ctx, 24, 0, 54, 0, IVORY, 2.2);
      poly(ctx, [[47, -6], [56, 0], [47, 6]], '#ffd166');

      // Elongated 3B axe swinging into upper arc
      ctx.save();
      ctx.translate(-22, 2);
      drawAxe3BSkin(ctx, 0.76, -0.32, true);
      ctx.restore();
    },

    // V3: 3B axe breaking past inner range ring + extended amber-ivory ghost-edge projection
    V3(ctx) {
      // Subtle inner dashed slate ring (old hitbox)
      ctx.save();
      ctx.setLineDash([5, 5]);
      arcStroke(ctx, -16, 0, 42, -Math.PI * 0.65, Math.PI * 0.65, rgba('#94a3b8', 0.65), 2.2);
      ctx.restore();

      // Extended ghost-edge projection (+25% further out)
      ctx.save();
      ctx.translate(16, 0);
      ctx.beginPath();
      ctx.moveTo(22, -56);
      ctx.quadraticCurveTo(58, -10, 20, 44);
      ctx.lineTo(10, 36);
      ctx.quadraticCurveTo(42, -10, 14, -48);
      ctx.closePath();
      ctx.fillStyle = rgba('#fbbf24', 0.36);
      ctx.fill();
      ctx.strokeStyle = '#fff3b0';
      ctx.lineWidth = 2.4;
      ctx.stroke();
      ctx.restore();

      // Radial hitbox expansion ticks connecting blade edge -> extended projection
      for (const ty of [-34, -8, 18]) {
        line(ctx, 22 + (ty === -8 ? 8 : 0), ty, 48 + (ty === -8 ? 8 : 0), ty, '#ffd166', 2.0);
        poly(ctx, [[44 + (ty === -8 ? 8 : 0), ty - 4.5], [52 + (ty === -8 ? 8 : 0), ty], [44 + (ty === -8 ? 8 : 0), ty + 4.5]], IVORY);
      }

      // Main 3B axe positioned slightly left-center
      ctx.save();
      ctx.translate(-22, 4);
      drawAxe3BSkin(ctx, 0.84, 0, false);
      ctx.restore();
    },
  },

  // ----------------------------------------------------------
  // #08 sword_extra — Lâmina Adicional (exact 8B layout + Kael's REAL daggers!)
  // ----------------------------------------------------------
  sword_extra: {
    // V1: Complete Kael assassin dagger + 2 staggered spectral phantoms
    V1(ctx) {
      ctx.save(); ctx.translate(-35, -14);
      drawKaelFullDagger(ctx, 0.82, 0.76, { fill: rgba('#38bdf8', 0.30), stroke: '#bae6fd' });
      ctx.restore();
      ctx.save(); ctx.translate(29, 20);
      drawKaelFullDagger(ctx, 0.82, 0.76, { fill: rgba('#a855f7', 0.34), stroke: '#e9d5ff' });
      ctx.restore();
      drawKaelFullDagger(ctx, 0.96, 0.76, null);
    },

    // V2: Kael's fierce wide notched spectral dagger (kael.lua:549-564) + 2 phantoms
    V2(ctx) {
      ctx.save(); ctx.translate(-35, -14);
      drawKaelEnergyDagger(ctx, 0.82, 0.76, { fill: rgba('#38bdf8', 0.32), stroke: '#bae6fd' });
      ctx.restore();
      ctx.save(); ctx.translate(29, 20);
      drawKaelEnergyDagger(ctx, 0.82, 0.76, { fill: rgba('#c084fc', 0.34), stroke: '#f3e8ff' });
      ctx.restore();
      drawKaelEnergyDagger(ctx, 0.96, 0.76, null);
    },

    // V3: Kael's thrown combat chevron blade (hazardsRenderer.lua:1180-1215) + 2 phantoms
    V3(ctx) {
      ctx.save(); ctx.translate(-35, -14);
      drawKaelChevronBlade(ctx, 0.80, 0.76, { fill: rgba('#38bdf8', 0.32), stroke: '#bae6fd' });
      ctx.restore();
      ctx.save(); ctx.translate(29, 20);
      drawKaelChevronBlade(ctx, 0.80, 0.76, { fill: rgba('#a855f7', 0.34), stroke: '#f3e8ff' });
      ctx.restore();
      drawKaelChevronBlade(ctx, 0.96, 0.76, null);
    },
  },

  // ----------------------------------------------------------
  // #09 sword_speed — Gume Astral (exact 9B layout + Kael's REAL daggers!)
  // ----------------------------------------------------------
  sword_speed: {
    // V1: Complete Kael assassin dagger thrusting corner-to-corner + amethyst->cyan shear wake
    V1(ctx) {
      // Sweeping amethyst-to-cyan wind-shear slash ribbon
      ctx.beginPath();
      ctx.moveTo(-74, 52);
      ctx.quadraticCurveTo(-20, 6, 46, -54);
      ctx.quadraticCurveTo(6, 4, -48, 66);
      ctx.closePath();
      ctx.fillStyle = '#9333ea';
      ctx.fill();
      line(ctx, -68, 34, -4, -28, '#e9d5ff', 2.8);
      line(ctx, -38, 68, 26, 4, '#38bdf8', 2.6);
      line(ctx, -58, 16, -12, -28, rgba('#f3e8ff', 0.82), 1.8);

      ctx.save();
      ctx.translate(10, -8);
      drawKaelFullDagger(ctx, 0.98, 0.78, null);
      ctx.restore();

      star4(ctx, 56, -54, 12, 3.2, '#ffffff');
    },

    // V2: Kael's fierce notched spectral dagger in sonic thrust + violet/cyan slipstream
    V2(ctx) {
      ctx.beginPath();
      ctx.moveTo(-74, 52);
      ctx.quadraticCurveTo(-20, 6, 46, -54);
      ctx.quadraticCurveTo(6, 4, -48, 66);
      ctx.closePath();
      ctx.fillStyle = '#7c3aed';
      ctx.fill();
      line(ctx, -68, 34, -4, -28, '#f3e8ff', 2.8);
      line(ctx, -38, 68, 26, 4, '#38bdf8', 2.6);
      line(ctx, -58, 16, -12, -28, rgba('#bae6fd', 0.8), 1.8);

      ctx.save();
      ctx.translate(10, -8);
      drawKaelEnergyDagger(ctx, 1.00, 0.78, null);
      ctx.restore();

      star4(ctx, 56, -54, 12, 3.2, '#ffffff');
    },

    // V3: Kael's barbed combat chevron streaking corner-to-corner
    V3(ctx) {
      ctx.beginPath();
      ctx.moveTo(-74, 52);
      ctx.quadraticCurveTo(-20, 6, 46, -54);
      ctx.quadraticCurveTo(6, 4, -48, 66);
      ctx.closePath();
      ctx.fillStyle = '#9333ea';
      ctx.fill();
      line(ctx, -68, 34, -4, -28, '#f3e8ff', 2.8);
      line(ctx, -38, 68, 26, 4, '#38bdf8', 2.6);
      line(ctx, -58, 16, -12, -28, rgba('#e9d5ff', 0.78), 1.8);

      ctx.save();
      ctx.translate(10, -8);
      drawKaelChevronBlade(ctx, 1.00, 0.78, null);
      ctx.restore();

      star4(ctx, 56, -54, 12, 3.2, '#ffffff');
    },
  },

  // ----------------------------------------------------------
  // #10 hammer_crush — Fenda Sísmica (Roland's REAL Holy Hammer + PURE WHITE groundCracks.lua fissures!)
  // ----------------------------------------------------------
  hammer_crush: {
    // V1: Roland's hammer at lower-center + wide ~105° frontal fan of pure white branching fissures above
    V1(ctx) {
      drawRolandPureWhiteFissures(ctx, {
        cx: 0,
        cy: 16,
        baseAngle: -Math.PI / 2,
        fanSpread: 1.92,
        trunkCount: 7,
        reachLen: 76,
        baseWidth: 4.2,
        epiRadius: 20,
        epiCount: 5,
        seed: 11,
      });
      ctx.save();
      ctx.translate(0, 42);
      drawRolandEditorialHammer(ctx, 0.80, -0.04);
      ctx.restore();
    },

    // V2: Exact 10B downward-slamming posture (Roland's hammer slamming into center-low floor) + dense pure white crack web
    V2(ctx) {
      drawRolandPureWhiteFissures(ctx, {
        cx: 0,
        cy: 34,
        baseAngle: Math.PI / 2,
        fanSpread: 2.55,
        trunkCount: 8,
        reachLen: 68,
        baseWidth: 4.0,
        epiRadius: 34,
        epiCount: 8,
        seed: 27,
      });
      // Slight ground-level lateral cracks flanking the hammer
      drawRolandPureWhiteFissures(ctx, {
        cx: 0,
        cy: 34,
        baseAngle: -Math.PI / 2,
        fanSpread: 2.8,
        trunkCount: 4,
        reachLen: 46,
        baseWidth: 3.0,
        epiRadius: 16,
        epiCount: 4,
        seed: 55,
      });
      ctx.save();
      ctx.translate(2, -14);
      drawRolandEditorialHammer(ctx, 0.84, Math.PI - 0.16);
      ctx.restore();
    },

    // V3: Oblique 3/4 hammer slam from top-left hitting lower-left epicenter + massive white crack cone right/up
    V3(ctx) {
      drawRolandPureWhiteFissures(ctx, {
        cx: -26,
        cy: 30,
        baseAngle: -0.44,
        fanSpread: 1.50,
        trunkCount: 7,
        reachLen: 94,
        baseWidth: 4.2,
        epiRadius: 24,
        epiCount: 6,
        seed: 73,
      });
      ctx.save();
      ctx.translate(-34, -8);
      drawRolandEditorialHammer(ctx, 0.78, 2.38);
      ctx.restore();
    },
  },
};
