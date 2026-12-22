// Hord Slayer — Card Icons Review: Batch 1 (Weapons — 11 upgrades × 3 distinct directions = 33 icons)
// Directions:
//   A — Selo do Tarô Arcano (minimalist gothic filigree, duotone + ivory + negative space)
//   B — Relíquia Forjada (editorial hard-edge cel-shaded artifact, dynamic 3/4 / diagonal framing)
//   C — Forja Geométrica (in-game hero weapons & faceted pickups aesthetic)
// Safe frame: centered at (0,0) in 192x192 cell, all art within [-76, +76].
// Strict rule: ZERO radialGlow halos, ZERO fat black sticker outlines, ZERO plastic candy gradients,
//              ZERO cartoon '+' badges, ZERO viewfinder corner brackets.

export const BATCH1_META = [
  {
    index: 1,
    id: 'axe_speed',
    title: 'Turbilhão Violento',
    badge: 'Machado',
    rarity: 'card-rare',
    desc: 'Faz os machados girarem mais rápido e causarem mais dano.',
    captionA: 'Vórtice circular de duas lâminas em lua crescente',
    captionB: 'Machado nórdico em diagonal com cortes caligráficos',
    captionC: 'Machado de Kragdor em órbita segmentada de 3 arcos',
  },
  {
    index: 2,
    id: 'axe_extra',
    title: 'Machado Adicional',
    badge: 'Machado',
    rarity: 'card-legendary',
    desc: 'Adiciona um machado que gira ao seu redor.',
    captionA: 'Par heráldico cruzado em X com estrela oca acima',
    captionB: 'Machado de ferro à frente e cópia espectral dourada',
    captionC: 'Formação orbital oposta (180°) com eixo facetado',
  },
  {
    index: 3,
    id: 'axe_radius',
    title: 'Gume Pesado',
    badge: 'Machado',
    rarity: 'card-rare',
    desc: 'Aumenta o alcance e o dano dos machados. No limite, só dano.',
    captionA: 'Alabarda simétrica larga com arcos de alcance gravados',
    captionB: 'Cutelo colossal em close com chanfros e onda de corte',
    captionC: 'Lâmina nórdica expandindo anel geométrico + setas laterais',
  },
  {
    index: 4,
    id: 'potion_volley',
    title: 'Salvo Alquímico',
    badge: 'Poção',
    rarity: 'card-legendary',
    desc: 'Lança um frasco adicional no mesmo alvo a cada ataque.',
    captionA: 'Três ampolas góticas esguias em leque de coroa',
    captionB: 'Arremesso balístico de dois frascos em arco com gotas',
    captionC: 'Três frascos facetados de Valéria em cascata diagonal',
  },
  {
    index: 5,
    id: 'potion_potency',
    title: 'Superposição Cáustica',
    badge: 'Poção',
    rarity: 'card-rare',
    desc: 'Aumenta o dano dos frascos e o tamanho das poças de ácido.',
    captionA: 'Alambique invertido sobre anéis concêntricos e espiral',
    captionB: 'Frasco estilhaçado sobre poça ácida borbulhante',
    captionC: 'Poça octogonal em camadas com bolhas quadradas e frasco',
  },
  {
    index: 6,
    id: 'staff_projectiles',
    title: 'Esfera Adicional',
    badge: 'Cajado',
    rarity: 'card-rare',
    desc: 'Dispara uma esfera mágica adicional a cada ataque.',
    captionA: 'Ponta de cetro canalizando 3 orbes em constelação',
    captionB: 'Rajada tripla de cometas solares cruzando o quadro',
    captionC: 'Cajado ígneo de Ignis com 3 esferas octogonais',
  },
  {
    index: 7,
    id: 'staff_pierce',
    title: 'Poder da Fênix',
    badge: 'Cajado',
    rarity: 'card-rare',
    desc: 'Faz as esferas atingirem mais um inimigo e causarem mais dano.',
    captionA: 'Lança geométrica da fênix fendendo dois selos',
    captionB: 'Cometa alado rompendo duas placas de obsidiana',
    captionC: 'Dardo solar facetado perfurando dois alvos hexagonais',
  },
  {
    index: 8,
    id: 'sword_extra',
    title: 'Lâmina Adicional',
    badge: 'Lâminas',
    rarity: 'card-rare',
    desc: 'Lança uma espada adicional a cada ataque.',
    captionA: 'Tríade simétrica de espadas astrais em leque ascendente',
    captionB: 'Espada forjada à frente com duas cópias fantasmagóricas',
    captionC: 'Três lâminas cristalinas de Kael em formação paralela',
  },
  {
    index: 9,
    id: 'sword_speed',
    title: 'Gume Astral',
    badge: 'Lâminas',
    rarity: 'card-rare',
    desc: 'Aumenta a velocidade de voo e o dano das espadas.',
    captionA: 'Espada esguia atravessando dois anéis sônicos ovais',
    captionB: 'Estocada diagonal com fita de corte e rastros velozes',
    captionC: 'Lâmina de Kael com duas silhuetas de pós-imagem',
  },
  {
    index: 10,
    id: 'hammer_crush',
    title: 'Fenda Sísmica',
    badge: 'Martelo',
    rarity: 'card-rare',
    desc: 'Aumenta o alcance e o dano dos golpes do martelo.',
    captionA: 'Malho frontal no vértice de 3 fendas douradas simétricas',
    captionB: 'Martelo cravado em basalto partindo o solo em brasa',
    captionC: 'Martelo de Roland no cone de 60° de rachaduras',
  },
  {
    index: 11,
    id: 'hammer_impact',
    title: 'Golpe Demolidor',
    badge: 'Martelo',
    rarity: 'card-rare',
    desc: 'Aumenta o dano dos golpes do martelo.',
    captionA: 'Emblema vertical de malho sobre estrela de impacto',
    captionB: 'Martelo em descida com arco de movimento e estilhaço',
    captionC: 'Close do martelo de Roland em explosão octogonal',
  },
];

// ============================================================
// SHARED CLEAN GEOMETRY HELPERS (NO radialGlow, NO fat strokes)
// ============================================================
const TAU = Math.PI * 2;
const INK_SOFT = '#0f1421';
const INK_GEO = '#0d121f';
const IVORY = '#fff6df';
const VOID = '#0b101d';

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

function strokePoly(ctx, pts, stroke, lw = 2) {
  polyPath(ctx, pts);
  ctx.strokeStyle = stroke;
  ctx.lineWidth = lw;
  ctx.stroke();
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

function diamond(ctx, x, y, rx, ry, fill, stroke = null, lw = 2) {
  poly(ctx, [[x, y - ry], [x + rx, y], [x, y + ry], [x - rx, y]], fill, stroke, lw);
}

function star4(ctx, x, y, ro, ri, fill, stroke = null, lw = 1.8) {
  const pts = [];
  for (let i = 0; i < 8; i++) {
    const a = -Math.PI / 2 + i * (Math.PI / 4);
    const r = i % 2 === 0 ? ro : ri;
    pts.push([x + Math.cos(a) * r, y + Math.sin(a) * r]);
  }
  poly(ctx, pts, fill, stroke, lw);
}

function octagonPts(cx, cy, rx, ry = rx, rot = Math.PI / 8) {
  const pts = [];
  for (let i = 0; i < 8; i++) {
    const a = rot + i * (TAU / 8);
    pts.push([cx + Math.cos(a) * rx, cy + Math.sin(a) * ry]);
  }
  return pts;
}

function hexPts(cx, cy, rx, ry = rx, rot = -Math.PI / 2) {
  const pts = [];
  for (let i = 0; i < 6; i++) {
    const a = rot + i * (TAU / 6);
    pts.push([cx + Math.cos(a) * rx, cy + Math.sin(a) * ry]);
  }
  return pts;
}

function squareGlint(ctx, x, y, s, color = IVORY) {
  ctx.fillStyle = color;
  ctx.fillRect(x - s * 0.5, y - s * 0.5, s, s);
}

function arcStroke(ctx, x, y, r, a0, a1, stroke, lw = 2.5, ccw = false) {
  ctx.beginPath();
  ctx.arc(x, y, r, a0, a1, ccw);
  ctx.strokeStyle = stroke;
  ctx.lineWidth = lw;
  ctx.stroke();
}

// ============================================================
// SHARED IN-GAME WEAPON HELPERS (Forja Geométrica — Option C only)
// ============================================================
// Faithful to love-app/src/render/heroes/kragdorAxe.lua
function drawKragdorGeoAxe(ctx, sc = 1, rot = 0, opts = {}) {
  const {
    steel = '#7f8c8d',
    steelLight = '#b2bec3',
    steelDark = '#4a5560',
    edge = '#f1c40f',
    edgeLight = '#fff3b0',
    wood = '#523424',
    woodLight = '#7c5038',
    leather = '#261a14',
    brass = '#f39c12',
    double = false,
    wide = false,
  } = opts;
  ctx.save();
  ctx.rotate(rot);
  ctx.scale(sc, sc);

  // Straight architectural haft
  poly(ctx, [[-4.5, -44], [4.5, -44], [5.5, 56], [-5.5, 56]], wood, INK_GEO, 2.4);
  fillPoly(ctx, [[-4.0, -43], [-0.2, -43], [-0.2, 55], [-4.8, 55]], woodLight);
  // Leather wrap ticks
  for (const yy of [18, 28, 38]) {
    line(ctx, -5, yy, 5, yy + 3.5, leather, 2.4);
    line(ctx, -4.5, yy + 2.8, 4.5, yy + 6.2, rgba(brass, 0.55), 1.2);
  }
  // Pommel cap
  poly(ctx, [[-6.5, 50], [6.5, 50], [5, 62], [-5, 62]], steelDark, INK_GEO, 2.2);
  fillPoly(ctx, [[-3, 53], [3, 53], [2.5, 58], [-2.5, 58]], brass);

  const drawBlade = (dir) => {
    const ext = wide ? 44 : 33;
    const topY = wide ? -46 : -39;
    const botY = wide ? 12 : 4;
    const pts = [
      [dir * 4.5, -24],
      [dir * (ext - 9), topY],
      [dir * ext, topY + 13],
      [dir * (ext - 4), (topY + botY) * 0.5 + 4],
      [dir * (ext + 1), botY - 2],
      [dir * (ext - 12), botY + 1],
      [dir * 4.5, -7],
    ];
    poly(ctx, pts, steel, INK_GEO, 2.4);
    // Mid-dark lower bevel facet
    fillPoly(ctx, [
      [dir * 5.2, -13],
      [dir * (ext - 11), (topY + botY) * 0.5 + 2],
      [dir * (ext - 12), botY - 0.5],
      [dir * 5.2, -8.5],
    ], steelDark);
    // Lit upper plane facet
    fillPoly(ctx, [
      [dir * 5.5, -22.5],
      [dir * (ext - 11), topY + 3],
      [dir * (ext - 13), -14],
      [dir * 5.5, -13],
    ], steelLight);
    // Honed golden edge bevel strip
    const edgePts = [
      [dir * (ext - 9), topY + 1],
      [dir * ext, topY + 13],
      [dir * (ext - 4), (topY + botY) * 0.5 + 4],
      [dir * (ext + 1), botY - 2],
      [dir * (ext - 5.5), botY - 3],
      [dir * (ext - 9), (topY + botY) * 0.5 + 4],
      [dir * (ext - 5.8), topY + 14],
      [dir * (ext - 13.5), topY + 4],
    ];
    fillPoly(ctx, edgePts, edge);
    // Crisp specular edge line
    ctx.beginPath();
    ctx.moveTo(dir * (ext - 8.5), topY + 2);
    ctx.lineTo(dir * (ext - 0.5), topY + 13);
    ctx.lineTo(dir * (ext - 4.2), (topY + botY) * 0.5 + 4);
    ctx.strokeStyle = edgeLight;
    ctx.lineWidth = 2.0;
    ctx.stroke();
  };

  drawBlade(1);
  if (double) {
    drawBlade(-1);
  } else {
    // Rear angular counterweight spike
    poly(ctx, [[-4.5, -22], [-18, -16], [-4.5, -10]], steelDark, INK_GEO, 2.2);
    fillPoly(ctx, [[-5.2, -20.5], [-15, -16], [-5.2, -16]], steelLight);
  }

  // Iron socket collar + top finial
  poly(ctx, [[-7, -27], [7, -27], [7, -4], [-7, -4]], steelDark, INK_GEO, 2.2);
  fillPoly(ctx, [[-5.5, -25.5], [-0.5, -25.5], [-0.5, -5.5], [-5.5, -5.5]], steelLight);
  diamond(ctx, 0, -15.5, 3.6, 5.2, brass, INK_GEO, 1.5);
  poly(ctx, [[-5, -27], [0, -45], [5, -27]], steel, INK_GEO, 2.2);
  fillPoly(ctx, [[-3.5, -28], [0, -42], [0, -28]], edgeLight);

  ctx.restore();
}

// Faithful to love-app/src/render/heroes/roland.lua
function drawRolandGeoHammer(ctx, sc = 1, rot = 0, opts = {}) {
  const {
    steel = '#57606f',
    steelLight = '#8f9fb2',
    steelDark = '#26303e',
    gold = '#f1c40f',
    goldLight = '#ffeaa7',
    goldDark = '#9a6b15',
    rune = '#fff3b0',
    wood = '#4b3123',
  } = opts;
  ctx.save();
  ctx.rotate(rot);
  ctx.scale(sc, sc);

  // Heavy handle
  poly(ctx, [[-5.5, -16], [5.5, -16], [6.5, 58], [-6.5, 58]], wood, INK_GEO, 2.4);
  fillPoly(ctx, [[-4.8, -14], [-0.4, -14], [-0.4, 56], [-5.5, 56]], '#754c34');
  for (const yy of [20, 32, 44]) {
    line(ctx, -6, yy, 6, yy + 2.5, goldDark, 2.2);
    line(ctx, -5, yy - 1, 5, yy + 1.5, gold, 1.2);
  }
  // Collar & pommel
  poly(ctx, [[-11, -18], [11, -18], [11, -10], [-11, -10]], gold, INK_GEO, 2.2);
  fillPoly(ctx, [[-9, -17], [3, -17], [3, -14], [-9, -14]], goldLight);
  poly(ctx, [[-10, 52], [10, 52], [7, 63], [-7, 63]], goldDark, INK_GEO, 2.2);
  fillPoly(ctx, [[-6, 54], [6, 54], [4, 58], [-4, 58]], gold);

  // Top spike finial
  poly(ctx, [[-10, -48], [0, -64], [10, -48]], gold, INK_GEO, 2.2);
  fillPoly(ctx, [[-7, -49], [0, -60], [0, -49]], goldLight);

  // Heavy chamfered rectangular head
  const hw = 40, hh = 21, cy = -30;
  const hPts = [
    [-hw + 6, cy - hh], [hw - 6, cy - hh],
    [hw, cy - hh + 6], [hw, cy + hh - 6],
    [hw - 6, cy + hh], [-hw + 6, cy + hh],
    [-hw, cy + hh - 6], [-hw, cy - hh + 6],
  ];
  poly(ctx, hPts, steel, INK_GEO, 2.6);
  // Top lit bevel
  fillPoly(ctx, [[-hw + 6, cy - hh + 1.5], [hw - 6, cy - hh + 1.5], [hw - 10, cy - 6], [-hw + 10, cy - 6]], steelLight);
  // Bottom shadow bevel
  fillPoly(ctx, [[-hw + 10, cy + 7], [hw - 10, cy + 7], [hw - 6, cy + hh - 1.5], [-hw + 6, cy + hh - 1.5]], steelDark);

  // Gold side striking plates
  poly(ctx, [[-hw - 5, cy - hh + 3], [-hw + 8, cy - hh + 1], [-hw + 8, cy + hh - 1], [-hw - 5, cy + hh - 3]], gold, INK_GEO, 2.2);
  fillPoly(ctx, [[-hw - 3.5, cy - hh + 4.5], [-hw + 6, cy - hh + 3], [-hw + 6, cy - 4], [-hw - 3.5, cy - 3]], goldLight);
  poly(ctx, [[hw - 8, cy - hh + 1], [hw + 5, cy - hh + 3], [hw + 5, cy + hh - 3], [hw - 8, cy + hh - 1]], goldDark, INK_GEO, 2.2);
  fillPoly(ctx, [[hw - 6, cy - hh + 3], [hw + 3.5, cy - hh + 4.5], [hw + 3.5, cy - 4], [hw - 6, cy - 4]], gold);

  // Recessed central rune plaque with cross
  poly(ctx, [[-14, cy - hh + 2.5], [14, cy - hh + 2.5], [14, cy + hh - 2.5], [-14, cy + hh - 2.5]], goldDark, INK_GEO, 2.0);
  poly(ctx, [[-9.5, cy - hh + 6.5], [9.5, cy - hh + 6.5], [9.5, cy + hh - 6.5], [-9.5, cy + hh - 6.5]], '#141d2e', INK_GEO, 1.5);
  line(ctx, 0, cy - 9, 0, cy + 9, rune, 3.0);
  line(ctx, -6, cy - 1, 6, cy - 1, rune, 3.0);
  diamond(ctx, 0, cy - 1, 2.4, 2.4, '#ffffff');
  squareGlint(ctx, -hw + 14, cy - hh + 7, 3.2, '#ffffff');

  ctx.restore();
}

// Faithful to Kael's astral blades in phase2_weapons_synergies.png
function drawKaelGeoSword(ctx, sc = 1, rot = 0, opts = {}) {
  const {
    light = '#e0ffff',
    mid = '#38bdf8',
    dark = '#0369a1',
    hilt = '#312e81',
    guard = '#c4b5fd',
    gem = '#00f5d4',
  } = opts;
  ctx.save();
  ctx.rotate(rot);
  ctx.scale(sc, sc);

  // Crisp faceted diamond-profile blade
  poly(ctx, [[0, -64], [10.5, -42], [8.5, 18], [-8.5, 18], [-10.5, -42]], mid, INK_GEO, 2.3);
  fillPoly(ctx, [[0, -61.5], [0, 16.5], [-7.2, 16.5], [-9.0, -41.5]], light);
  fillPoly(ctx, [[0, -61.5], [9.0, -41.5], [7.2, 16.5], [0, 16.5]], dark);
  fillPoly(ctx, [[0, -48], [3.5, -36], [2.5, 10], [0, 14], [-2.5, 10], [-3.5, -36]], '#ffffff');

  // Angular crossguard
  poly(ctx, [
    [-23, 14], [-9, 17], [0, 12], [9, 17], [23, 14],
    [16, 25], [6, 26], [0, 30], [-6, 26], [-16, 25],
  ], guard, INK_GEO, 2.2);
  fillPoly(ctx, [[-21, 15.5], [0, 13.5], [0, 21], [-15, 23]], '#ede9fe');
  diamond(ctx, 0, 21, 4.2, 5.5, gem, INK_GEO, 1.5);

  // Handle & pommel
  poly(ctx, [[-4.2, 26], [4.2, 26], [4.2, 48], [-4.2, 48]], hilt, INK_GEO, 2.2);
  line(ctx, -4, 33, 4, 30, guard, 1.5);
  line(ctx, -4, 41, 4, 38, guard, 1.5);
  poly(ctx, [[0, 46], [8, 52], [0, 61], [-8, 52]], guard, INK_GEO, 2.0);
  diamond(ctx, 0, 53.5, 2.5, 3, gem);

  ctx.restore();
}

// Faithful to Valéria's angular triangular flask in phase1_heroes_sheet_1280x720.png
function drawValeriaGeoFlask(ctx, sc = 1, rot = 0, opts = {}) {
  const {
    liqLight = '#e879f9',
    liqMid = '#9333ea',
    liqDark = '#4c1d95',
    bubble = '#bef264',
    glass = '#e2e8f0',
  } = opts;
  ctx.save();
  ctx.rotate(rot);
  ctx.scale(sc, sc);

  // Body angular Erlenmeyer trapezoid
  const body = [[-9, -30], [9, -30], [9, -12], [31, 30], [26, 36], [-26, 36], [-31, 30], [-9, -12]];
  poly(ctx, body, '#1a1f32', INK_GEO, 2.5);

  // Faceted caustic liquid fill
  const liq = [[-16, 4], [16, 4], [28.5, 29], [24.5, 33.8], [-24.5, 33.8], [-28.5, 29]];
  fillPoly(ctx, liq, liqMid);
  // Dark right bevel
  fillPoly(ctx, [[0, 4], [16, 4], [28.5, 29], [24.5, 33.8], [0, 33.8]], liqDark);
  // Bright meniscus top strip
  fillPoly(ctx, [[-15.5, 4], [15.5, 4], [18, 9], [-18, 9]], liqLight);
  // Left glass facet reflection strip
  fillPoly(ctx, [[-7.2, -26], [-3.2, -26], [-18, 28], [-23.5, 28]], rgba('#ffffff', 0.45));
  // Acid lime crystal flecks inside
  squareGlint(ctx, -9, 20, 5.5, bubble);
  squareGlint(ctx, 8, 25, 4.2, '#f5d0fe');
  squareGlint(ctx, 2, 13, 3.6, bubble);

  // Clean structural outline re-stroke
  strokePoly(ctx, body, INK_GEO, 2.5);
  line(ctx, -6.5, -24, -6.5, -12, rgba(glass, 0.85), 1.8);
  line(ctx, -6.5, -12, -25.5, 27, rgba(glass, 0.72), 1.8);

  // Lip collar & flat cork stopper
  poly(ctx, [[-13, -34], [13, -34], [13, -27], [-13, -27]], glass, INK_GEO, 2.2);
  poly(ctx, [[-7.5, -45], [7.5, -45], [6.5, -34], [-6.5, -34]], '#a16207', INK_GEO, 2.2);
  fillPoly(ctx, [[-6.5, -43.5], [0, -43.5], [0, -35], [-5.5, -35]], '#eab308');

  ctx.restore();
}

// ============================================================
// ALL 11 WEAPONS × 3 DISTINCT DIRECTIONS (A / B / C)
// ============================================================
export const DRAWERS_BATCH1 = {
  // ----------------------------------------------------------
  // 1. axe_speed — Turbilhão Violento
  // ----------------------------------------------------------
  axe_speed: {
    // A: Selo do Tarô — Circular vortex formed by 2 stylized crescent axe blades around diamond hub
    A(ctx) {
      const gold = '#ffd166';
      const ember = '#e88b25';
      // Fine engraved circular guide ring
      arcStroke(ctx, 0, 0, 62, 0, TAU, rgba(gold, 0.25), 1.6);
      arcStroke(ctx, 0, 0, 44, -0.5, 2.1, rgba(IVORY, 0.4), 1.6);
      arcStroke(ctx, 0, 0, 44, Math.PI - 0.5, Math.PI + 2.1, rgba(IVORY, 0.4), 1.6);

      // Two symmetrical crescent vortex axe blades rotating counter-clockwise
      for (let i = 0; i < 2; i++) {
        ctx.save();
        ctx.rotate(i * Math.PI - 0.25);
        // Main swept crescent blade
        ctx.beginPath();
        ctx.moveTo(8, -14);
        ctx.quadraticCurveTo(36, -54, 62, -22);
        ctx.quadraticCurveTo(70, 8, 44, 42);
        ctx.quadraticCurveTo(50, 12, 34, -10);
        ctx.quadraticCurveTo(22, -24, 6, -6);
        ctx.closePath();
        ctx.fillStyle = i === 0 ? gold : ember;
        ctx.fill();

        // Crisp ivory razor leading edge
        ctx.beginPath();
        ctx.moveTo(14, -22);
        ctx.quadraticCurveTo(40, -51, 61, -22);
        ctx.quadraticCurveTo(68, 6, 44, 40);
        ctx.strokeStyle = IVORY;
        ctx.lineWidth = 2.6;
        ctx.stroke();

        // Carved directional notch chevron near trailing tip
        fillPoly(ctx, [[34, 44], [24, 52], [38, 56]], gold);
        // Negative-space cutout slot inside blade body
        poly(ctx, [[27, -26], [42, -22], [39, -11], [28, -16]], VOID);
        ctx.restore();
      }
      // Central compass diamond hub
      diamond(ctx, 0, 0, 15, 15, VOID, gold, 2.8);
      diamond(ctx, 0, 0, 7, 7, IVORY);
      for (let i = 0; i < 4; i++) {
        ctx.save();
        ctx.rotate(i * Math.PI / 2);
        fillPoly(ctx, [[0, -24], [3.5, -16], [-3.5, -16]], gold);
        ctx.restore();
      }
    },

    // B: Relíquia Forjada — Diagonal single-bearded Nordic axe wrapped in sharp calligraphic slash ribbons
    B(ctx) {
      // Back sweeping calligraphic slash ribbon (behind axe)
      ctx.beginPath();
      ctx.moveTo(-64, 18);
      ctx.quadraticCurveTo(-56, -64, 18, -62);
      ctx.quadraticCurveTo(60, -58, 66, -22);
      ctx.quadraticCurveTo(44, -46, 6, -46);
      ctx.quadraticCurveTo(-40, -44, -48, 22);
      ctx.closePath();
      ctx.fillStyle = '#c2650c';
      ctx.fill();
      ctx.beginPath();
      ctx.moveTo(-54, -2);
      ctx.quadraticCurveTo(-44, -54, 22, -52);
      ctx.quadraticCurveTo(48, -50, 62, -26);
      ctx.strokeStyle = rgba(IVORY, 0.85);
      ctx.lineWidth = 2.2;
      ctx.stroke();

      // Diagonal single-bearded forged Nordic war axe (prominent over back ribbon)
      ctx.save();
      ctx.rotate(-0.62);
      ctx.translate(-2, 5);
      ctx.scale(1.06, 1.06);
      // Curved ash haft
      poly(ctx, [[-4.5, -48], [4.5, -48], [6, 56], [-4, 58]], '#4a3123', INK_SOFT, 2.0);
      fillPoly(ctx, [[-3.8, -46], [0.5, -46], [1.2, 54], [-3.2, 55]], '#7c553b');
      // Chipped leather wraps
      poly(ctx, [[-5.5, 22], [5.8, 19], [6, 25], [-5.2, 28]], '#b45309', INK_SOFT, 1.4);
      poly(ctx, [[-5, 34], [6.2, 31], [6.4, 37], [-4.8, 40]], '#b45309', INK_SOFT, 1.4);
      // Forged brass pommel spike
      poly(ctx, [[-5, 55], [7, 54], [2, 67]], '#d9a441', INK_SOFT, 1.8);

      // Single bearded dark steel blade (cel-shaded)
      ctx.beginPath();
      ctx.moveTo(4, -36);
      ctx.quadraticCurveTo(28, -40, 48, -50);
      ctx.quadraticCurveTo(56, -24, 46, 10);
      ctx.lineTo(39, 7); // battle nick
      ctx.lineTo(42, 16);
      ctx.quadraticCurveTo(24, 6, 4, -8);
      ctx.closePath();
      ctx.fillStyle = '#334155';
      ctx.fill();
      ctx.strokeStyle = INK_SOFT;
      ctx.lineWidth = 2.0;
      ctx.stroke();

      // Lit flat upper steel plane
      fillPoly(ctx, [[6, -33], [36, -39], [31, -18], [6, -20]], '#64748b');
      // Hot ember honed edge wedge
      ctx.beginPath();
      ctx.moveTo(40, -45);
      ctx.lineTo(48, -50);
      ctx.quadraticCurveTo(56, -24, 46, 10);
      ctx.lineTo(39, 7);
      ctx.lineTo(42, 16);
      ctx.lineTo(34, 10);
      ctx.quadraticCurveTo(45, -20, 40, -45);
      ctx.closePath();
      ctx.fillStyle = '#f59e0b';
      ctx.fill();
      // Razor bone-white edge highlight
      ctx.beginPath();
      ctx.moveTo(47, -48);
      ctx.quadraticCurveTo(54, -24, 45, 8);
      ctx.strokeStyle = IVORY;
      ctx.lineWidth = 2.6;
      ctx.stroke();

      // Rear iron hook & socket collar
      poly(ctx, [[-4.5, -34], [-17, -28], [-12, -16], [-4.5, -14]], '#1e293b', INK_SOFT, 1.8);
      poly(ctx, [[-7, -38], [6.5, -38], [6.5, -6], [-7, -6]], '#475569', INK_SOFT, 1.8);
      fillPoly(ctx, [[-5.5, -36], [0, -36], [0, -8], [-5.5, -8]], '#94a3b8');
      ctx.restore();

      // Front tapered razor slash ribbon (in front of handle)
      ctx.beginPath();
      ctx.moveTo(58, -4);
      ctx.quadraticCurveTo(64, 52, -4, 62);
      ctx.quadraticCurveTo(-48, 66, -64, 34);
      ctx.quadraticCurveTo(-36, 52, 0, 46);
      ctx.quadraticCurveTo(44, 38, 48, -2);
      ctx.closePath();
      ctx.fillStyle = '#f59e0b';
      ctx.fill();
      ctx.beginPath();
      ctx.moveTo(54, 4);
      ctx.quadraticCurveTo(52, 48, -2, 54);
      ctx.quadraticCurveTo(-38, 56, -58, 36);
      ctx.strokeStyle = IVORY;
      ctx.lineWidth = 2.4;
      ctx.stroke();
    },

    // C: Forja Geométrica — Kragdor Nordic axe tangent to segmented 3-arc angular orbit ring
    C(ctx) {
      // Segmented 3-arc angular orbit ring
      const R = 54;
      for (let i = 0; i < 3; i++) {
        const a0 = i * (TAU / 3) - 0.1;
        const a1 = a0 + 1.50;
        arcStroke(ctx, 0, 2, R, a0, a1, i === 0 ? '#f1c40f' : '#94a3b8', i === 0 ? 6.2 : 4.8);
        arcStroke(ctx, 0, 2, R + 2, a0, a1 - 0.25, i === 0 ? '#fff3b0' : '#cbd5e1', 1.8);
        // Angular arrow tip at leading edge of each arc
        const tx = Math.cos(a1) * R;
        const ty = 2 + Math.sin(a1) * R;
        ctx.save();
        ctx.translate(tx, ty);
        ctx.rotate(a1 + Math.PI * 0.5);
        poly(ctx, [[11, 0], [-6.5, -7.5], [-3, 0], [-6.5, 7.5]], i === 0 ? '#f1c40f' : '#cbd5e1', INK_GEO, 1.8);
        ctx.restore();
      }
      // Small central rotation diamond marker
      diamond(ctx, 0, 2, 7.5, 7.5, '#26303e', '#f1c40f', 2.2);
      squareGlint(ctx, 0, 2, 3.4, '#fff3b0');

      // Kragdor Nordic axe riding tangent on the right/top arc
      ctx.save();
      ctx.translate(-2, -4);
      drawKragdorGeoAxe(ctx, 1.02, 0.55, { double: false, edge: '#f1c40f' });
      ctx.restore();
    },
  },

  // ----------------------------------------------------------
  // 2. axe_extra — Machado Adicional (NO '+' badge!)
  // ----------------------------------------------------------
  axe_extra: {
    // A: Selo do Tarô — Heraldic crossed twin crescent battle-axes with hollow star crest above
    A(ctx) {
      const gold = '#ffd166';
      const brass = '#c8922f';
      const drawHeraldicAxe = (flip) => {
        ctx.save();
        ctx.scale(flip, 1);
        ctx.rotate(0.70);
        // Slender tapered shaft
        poly(ctx, [[-2.6, -48], [2.6, -48], [3.6, 62], [-3.6, 62]], flip === 1 ? '#e2e8f0' : '#94a3b8');
        // Outward-facing crescent war-blade flaring cleanly away from center
        ctx.beginPath();
        ctx.moveTo(2.6, -34);
        ctx.quadraticCurveTo(22, -46, 38, -40);
        ctx.quadraticCurveTo(50, -16, 36, 12);
        ctx.quadraticCurveTo(20, 4, 2.6, -6);
        ctx.closePath();
        ctx.fillStyle = flip === 1 ? gold : brass;
        ctx.fill();
        // Ivory honed rim
        ctx.beginPath();
        ctx.moveTo(36, -39);
        ctx.quadraticCurveTo(49, -16, 35, 11);
        ctx.strokeStyle = IVORY;
        ctx.lineWidth = 2.6;
        ctx.stroke();
        // Inner Gothic cutout
        poly(ctx, [[12, -26], [28, -28], [30, -10], [12, -14]], VOID);
        // Top spear & pommel diamond
        poly(ctx, [[-4, -44], [0, -59], [4, -44]], IVORY);
        diamond(ctx, 0, 62, 5.5, 7, gold);
        ctx.restore();
      };
      ctx.save();
      ctx.translate(0, 6);
      drawHeraldicAxe(-1);
      drawHeraldicAxe(1);
      ctx.restore();

      // Subtle diamond seal at crossing
      diamond(ctx, 0, 14, 9, 9, VOID, gold, 2.4);
      diamond(ctx, 0, 14, 3.8, 3.8, IVORY);

      // Hollow golden 4-point ascension star nestled cleanly above the crossing
      star4(ctx, 0, -48, 15, 5.5, VOID, gold, 2.6);
      diamond(ctx, 0, -48, 3.8, 3.8, IVORY);
    },

    // B: Relíquia Forjada — Physical iron/brass axe foreground + molten-gold spectral twin emerging behind
    B(ctx) {
      // Back spectral molten-gold axe emerging behind & right
      ctx.save();
      ctx.translate(21, -8);
      ctx.rotate(0.40);
      ctx.scale(0.95, 0.95);
      poly(ctx, [[-4.0, -42], [4.0, -42], [4.8, 50], [-4.8, 50]], rgba('#f59e0b', 0.56), '#ffd166', 2.0);
      ctx.beginPath();
      ctx.moveTo(4.0, -34);
      ctx.quadraticCurveTo(28, -46, 45, -40);
      ctx.quadraticCurveTo(54, -12, 38, 18);
      ctx.quadraticCurveTo(22, 6, 4.0, -6);
      ctx.closePath();
      ctx.fillStyle = rgba('#fbbf24', 0.62);
      ctx.fill();
      ctx.strokeStyle = '#fff3c4';
      ctx.lineWidth = 2.6;
      ctx.stroke();
      // Spectral inner energy ribs
      line(ctx, 18, -26, 36, -22, IVORY, 1.9);
      line(ctx, 16, -10, 38, -6, IVORY, 1.7);
      ctx.restore();

      // Sharp motion separation chevrons between physical & manifested axe
      poly(ctx, [[0, -52], [11, -46], [2, -40], [6, -46]], '#ffd166');
      poly(ctx, [[-4, -36], [5, -31], [-2, -26], [1, -31]], IVORY);

      // Foreground physical forged iron-and-brass axe
      ctx.save();
      ctx.translate(-18, 6);
      ctx.rotate(-0.32);
      ctx.scale(0.95, 0.95);
      poly(ctx, [[-4.8, -48], [4.8, -48], [5.5, 56], [-5.5, 56]], '#4a3123', INK_SOFT, 2.2);
      fillPoly(ctx, [[-3.8, -46], [0.5, -46], [0.5, 54], [-4.5, 54]], '#7c553b');
      poly(ctx, [[-5.8, 22], [5.8, 20], [5.8, 26], [-5.8, 28]], '#d9a441', INK_SOFT, 1.5);
      poly(ctx, [[-5.8, 34], [5.8, 32], [5.8, 38], [-5.8, 40]], '#d9a441', INK_SOFT, 1.5);
      poly(ctx, [[-6.5, 53], [6.5, 53], [0, 66]], '#b45309', INK_SOFT, 2.0);
      // Forged heavy blade
      ctx.beginPath();
      ctx.moveTo(-4, -34);
      ctx.quadraticCurveTo(-24, -44, -42, -40);
      ctx.quadraticCurveTo(-50, -14, -38, 16);
      ctx.quadraticCurveTo(-20, 6, -4, -6);
      ctx.closePath();
      ctx.fillStyle = '#475569';
      ctx.fill();
      ctx.strokeStyle = INK_SOFT;
      ctx.lineWidth = 2.0;
      ctx.stroke();
      fillPoly(ctx, [[-6, -30], [-30, -37], [-27, -14], [-6, -18]], '#94a3b8');
      ctx.beginPath();
      ctx.moveTo(-40, -39);
      ctx.quadraticCurveTo(-48, -14, -37, 15);
      ctx.strokeStyle = '#fde68a';
      ctx.lineWidth = 3.2;
      ctx.stroke();
      // Socket + brass studs
      poly(ctx, [[-7, -36], [7, -36], [7, -5], [-7, -5]], '#334155', INK_SOFT, 2.0);
      squareGlint(ctx, 0, -28, 3.6, '#ffd166');
      squareGlint(ctx, 0, -13, 3.6, '#ffd166');
      ctx.restore();
    },

    // C: Forja Geométrica — Diegetic top-down orbital pair clearly separated across a wide orbit rail
    C(ctx) {
      // Wide elliptical geometric orbital track
      ctx.save();
      ctx.beginPath();
      ctx.ellipse(0, 8, 52, 22, -0.14, 0.25, Math.PI - 0.25);
      ctx.strokeStyle = '#f1c40f'; ctx.lineWidth = 3.6; ctx.stroke();
      ctx.beginPath();
      ctx.ellipse(0, 8, 52, 22, -0.14, Math.PI + 0.25, TAU - 0.25);
      ctx.strokeStyle = '#d97706'; ctx.lineWidth = 3.0; ctx.stroke();
      ctx.restore();

      // Central faceted hero hub
      poly(ctx, octagonPts(0, 8, 12, 12), '#26303e', '#f1c40f', 2.4);
      diamond(ctx, 0, 8, 5.5, 5.5, '#fff3b0');

      // Two unmistakable Kragdor axes standing upright/outward at opposite flanks
      ctx.save();
      ctx.translate(-34, -6);
      drawKragdorGeoAxe(ctx, 0.80, -0.18, { double: false, edge: '#f1c40f' });
      ctx.restore();

      ctx.save();
      ctx.translate(34, 4);
      ctx.scale(-1, 1);
      drawKragdorGeoAxe(ctx, 0.80, -0.18, { double: false, edge: '#f1c40f', steel: '#8f9fb0', steelLight: '#d5dfe8' });
      ctx.restore();

      // Orbit diamond ticks
      diamond(ctx, -4, -15, 4.2, 4.2, '#ffd166', INK_GEO, 1.4);
      diamond(ctx, 4, 31, 4.2, 4.2, '#ffd166', INK_GEO, 1.4);
    },
  },

  // ----------------------------------------------------------
  // 3. axe_radius — Gume Pesado (NO camera viewfinder brackets!)
  // ----------------------------------------------------------
  axe_radius: {
    // A: Selo do Tarô — Monumental wide double-bitted great-axe with concentric reach arcs engraved
    A(ctx) {
      const gold = '#ffd166';
      const ember = '#d97706';
      // Wide delicate base reach arcs extending behind blades
      arcStroke(ctx, 0, -4, 68, -0.68, 0.68, rgba(gold, 0.38), 2.0);
      arcStroke(ctx, 0, -4, 68, Math.PI - 0.68, Math.PI + 0.68, rgba(gold, 0.38), 2.0);

      // Center vertical spear shaft
      poly(ctx, [[-4.5, -48], [4.5, -48], [5.5, 62], [-5.5, 62]], '#334155', gold, 1.6);
      poly(ctx, [[-5, -44], [0, -68], [5, -44]], IVORY);
      diamond(ctx, 0, 62, 6, 8, gold);

      // Monumental symmetrical wide double-bitted blades
      for (const dir of [-1, 1]) {
        ctx.beginPath();
        ctx.moveTo(dir * 5, -24);
        ctx.quadraticCurveTo(dir * 32, -32, dir * 56, -48);
        ctx.quadraticCurveTo(dir * 72, -6, dir * 54, 34);
        ctx.quadraticCurveTo(dir * 30, 14, dir * 5, 6);
        ctx.closePath();
        ctx.fillStyle = dir === -1 ? gold : ember;
        ctx.fill();

        // Ivory outer cutting crescent
        ctx.beginPath();
        ctx.moveTo(dir * 55, -47);
        ctx.quadraticCurveTo(dir * 70, -6, dir * 53, 33);
        ctx.strokeStyle = IVORY;
        ctx.lineWidth = 3.0;
        ctx.stroke();

        // Engraved concentric reach arcs carved into the blade (negative space)
        arcStroke(ctx, dir * 5, -7, 26, dir === 1 ? -0.62 : Math.PI - 0.58, dir === 1 ? 0.58 : Math.PI + 0.62, VOID, 2.4);
        arcStroke(ctx, dir * 5, -7, 41, dir === 1 ? -0.64 : Math.PI - 0.60, dir === 1 ? 0.60 : Math.PI + 0.64, VOID, 2.4);
      }
      // Central collar sigil
      poly(ctx, [[-11, -24], [11, -24], [11, 6], [-11, 6]], VOID, gold, 2.2);
      diamond(ctx, 0, -9, 6, 9, IVORY);
    },

    // B: Relíquia Forjada — Colossal executioner's axe head close-up (~75% frame) + metallic shock arc
    B(ctx) {
      ctx.save();
      ctx.translate(5, 0);
      ctx.scale(0.95, 0.95);
      // Sweeping sharp metallic shock arc extending right outer reach
      ctx.beginPath();
      ctx.moveTo(42, -62);
      ctx.quadraticCurveTo(78, -6, 36, 56);
      ctx.quadraticCurveTo(64, -4, 42, -62);
      ctx.closePath();
      ctx.fillStyle = '#f59e0b';
      ctx.fill();
      ctx.beginPath();
      ctx.moveTo(46, -56);
      ctx.quadraticCurveTo(72, -6, 40, 48);
      ctx.strokeStyle = IVORY;
      ctx.lineWidth = 2.6;
      ctx.stroke();

      // Short thick forged iron grip anchored lower-left
      poly(ctx, [[-48, -56], [-32, -56], [-28, 66], [-48, 66]], '#4a3123', INK_SOFT, 2.4);
      fillPoly(ctx, [[-46, -54], [-39, -54], [-38, 64], [-46, 64]], '#85583d');
      poly(ctx, [[-50, 34], [-26, 30], [-26, 40], [-50, 44]], '#94a3b8', INK_SOFT, 1.8);
      poly(ctx, [[-50, 50], [-26, 46], [-26, 56], [-50, 60]], '#94a3b8', INK_SOFT, 1.8);

      // Massive bearded cleaver head dominating frame
      ctx.beginPath();
      ctx.moveTo(-30, -48);
      ctx.quadraticCurveTo(8, -52, 34, -64);
      ctx.quadraticCurveTo(66, -12, 32, 46);
      ctx.lineTo(20, 36); // heavy notch
      ctx.lineTo(25, 50);
      ctx.quadraticCurveTo(-4, 24, -30, 8);
      ctx.closePath();
      ctx.fillStyle = '#3c4d63';
      ctx.fill();
      ctx.strokeStyle = INK_SOFT;
      ctx.lineWidth = 2.6;
      ctx.stroke();

      // Hammered flat bevel planes (cel-shaded)
      fillPoly(ctx, [[-26, -42], [20, -52], [14, -12], [-26, -14]], '#7c8ea3');
      fillPoly(ctx, [[-26, -12], [14, -10], [8, 22], [-26, 4]], '#4d6078');
      // Chipped battle nicks on spine
      poly(ctx, [[-6, -50], [1, -43], [7, -51]], VOID);
      poly(ctx, [[12, 2], [20, 8], [16, 15]], rgba('#1e293b', 0.9));

      // Wide glowing ember-gold honed blade face
      ctx.beginPath();
      ctx.moveTo(22, -57);
      ctx.lineTo(34, -64);
      ctx.quadraticCurveTo(66, -12, 32, 46);
      ctx.lineTo(20, 36);
      ctx.lineTo(25, 50);
      ctx.lineTo(14, 40);
      ctx.quadraticCurveTo(44, -10, 22, -57);
      ctx.closePath();
      ctx.fillStyle = '#e67e22';
      ctx.fill();
      ctx.beginPath();
      ctx.moveTo(32, -61);
      ctx.quadraticCurveTo(62, -12, 31, 43);
      ctx.strokeStyle = IVORY;
      ctx.lineWidth = 3.2;
      ctx.stroke();

      // Heavy iron socket strap & brass rivets
      poly(ctx, [[-52, -52], [-24, -52], [-24, 12], [-52, 12]], '#273447', INK_SOFT, 2.4);
      fillPoly(ctx, [[-50, -50], [-40, -50], [-40, 10], [-50, 10]], '#64748b');
      for (const ry of [-40, -20, 0]) {
        diamond(ctx, -37, ry, 4.2, 4.2, '#fbbf24', INK_SOFT, 1.4);
      }
      ctx.restore();
    },

    // C: Forja Geométrica — Wide faceted Nordic axe breaking from inner ring to outer arc + flank chevrons
    C(ctx) {
      // Inner base radius ring (dashed geometric segments)
      ctx.save();
      ctx.setLineDash([7, 6]);
      arcStroke(ctx, 0, -4, 34, 0, TAU, rgba('#94a3b8', 0.6), 2.0);
      ctx.restore();

      // Outer expanded reach arc
      arcStroke(ctx, 0, -4, 58, -0.82, 0.82, '#f1c40f', 3.2);
      arcStroke(ctx, 0, -4, 58, Math.PI - 0.82, Math.PI + 0.82, '#f1c40f', 3.2);

      // Subtle outward triangular reach chevrons on flanks
      poly(ctx, [[64, -4], [74, -4], [64, -14]], '#f1c40f');
      poly(ctx, [[64, -4], [74, -4], [64, 6]], '#d97706');
      poly(ctx, [[62, -4], [70, -4], [62, -11]], '#fff3b0');

      poly(ctx, [[-64, -4], [-74, -4], [-64, -14]], '#f1c40f');
      poly(ctx, [[-64, -4], [-74, -4], [-64, 6]], '#d97706');
      poly(ctx, [[-62, -4], [-70, -4], [-62, -11]], '#fff3b0');

      // Oversized double-bitted Kragdor Nordic axe
      drawKragdorGeoAxe(ctx, 1.06, 0, { double: true, wide: true, edge: '#f1c40f' });
    },
  },

  // ----------------------------------------------------------
  // 4. potion_volley — Salvo Alquímico (NO '+' badge!)
  // ----------------------------------------------------------
  potion_volley: {
    // A: Selo do Tarô — 3 slender gothic apothecary vials in symmetrical crown/trident fan
    A(ctx) {
      const ameth = '#c084fc';
      const deep = '#6d28d9';
      const drawVial = (tx, ty, rot, sc, bright) => {
        ctx.save();
        ctx.translate(tx, ty);
        ctx.rotate(rot);
        ctx.scale(sc, sc);
        // Glass silhouette (tall slender diamond-base vial)
        const body = [[-6.5, -36], [6.5, -36], [6.5, -18], [18, 18], [0, 42], [-18, 18], [-6.5, -18]];
        poly(ctx, body, VOID, bright ? IVORY : ameth, 2.2);
        // Luminous geometric liquid level
        fillPoly(ctx, [[-11, -2], [11, -2], [16, 17], [0, 38], [-16, 17]], bright ? ameth : deep);
        line(ctx, -11, -2, 11, -2, IVORY, 2.0);
        // Tiny central diamond sparkle inside liquid
        diamond(ctx, 0, 14, 4, 6, IVORY);
        // Stopper cap
        poly(ctx, [[-9, -39], [9, -39], [9, -33], [-9, -33]], '#ffd166');
        poly(ctx, [[-4.5, -49], [4.5, -49], [3.5, -39], [-3.5, -39]], bright ? IVORY : '#cbd5e1');
        ctx.restore();
      };
      drawVial(-32, 8, -0.42, 0.86, false);
      drawVial(32, 8, 0.42, 0.86, false);
      drawVial(0, -4, 0, 1.0, true);
      // Subtle connecting crown arc beneath
      arcStroke(ctx, 0, 36, 42, Math.PI * 0.18, Math.PI * 0.82, rgba('#ffd166', 0.55), 1.8);
    },

    // B: Relíquia Forjada — Mid-air ballistic throw of 2 dark blown-glass flasks + droplets & streaks
    B(ctx) {
      // Crisp hard-edged ballistic motion streaks (top-left -> bottom-right)
      fillPoly(ctx, [[-68, -50], [-20, -24], [-28, -16], [-64, -40]], rgba('#c084fc', 0.55));
      fillPoly(ctx, [[-56, -22], [-4, 2], [-10, 10], [-52, -14]], rgba('#a3e635', 0.65));
      fillPoly(ctx, [[-40, -64], [14, -36], [6, -28], [-38, -56]], rgba('#e9d5ff', 0.55));

      const drawBlownFlask = (x, y, rot, sc, back) => {
        ctx.save();
        ctx.translate(x, y);
        ctx.rotate(rot);
        ctx.scale(sc, sc);
        // Rounded dark apothecary flask
        ctx.beginPath();
        ctx.moveTo(-10, -34);
        ctx.lineTo(10, -34);
        ctx.lineTo(10, -14);
        ctx.quadraticCurveTo(34, -4, 32, 22);
        ctx.quadraticCurveTo(30, 38, 0, 38);
        ctx.quadraticCurveTo(-30, 38, -32, 22);
        ctx.quadraticCurveTo(-34, -4, -10, -14);
        ctx.closePath();
        ctx.fillStyle = back ? '#18142a' : '#201836';
        ctx.fill();

        // Clip liquid inside
        ctx.save();
        ctx.clip();
        fillPoly(ctx, [[-38, 4], [38, -8], [38, 42], [-38, 42]], back ? '#7e22ce' : '#a855f7');
        fillPoly(ctx, [[0, -2], [38, -8], [38, 42], [0, 42]], back ? '#4c1d95' : '#6b21a8');
        // Surface caustic highlight band
        fillPoly(ctx, [[-38, 4], [38, -8], [38, -2], [-38, 10]], '#e879f9');
        // Hard cel-shaded glass specular wedge
        fillPoly(ctx, [[-21, -2], [-12, -4], [-14, 26], [-23, 22]], rgba('#ffffff', 0.42));
        // Toxic lime bubble
        ctx.fillStyle = '#bef264';
        ctx.beginPath(); ctx.arc(-9, 20, 4.5, 0, TAU); ctx.fill();
        ctx.beginPath(); ctx.arc(8, 12, 3.0, 0, TAU); ctx.fill();
        ctx.restore();

        // Thin dark edge & neck leather strap
        ctx.strokeStyle = INK_SOFT;
        ctx.lineWidth = 2.4;
        ctx.stroke();
        // Wax-sealed leather stopper
        poly(ctx, [[-13, -37], [13, -37], [12, -29], [-12, -29]], '#cbd5e1', INK_SOFT, 1.8);
        poly(ctx, [[-9, -49], [9, -49], [8, -36], [-8, -36]], '#92400e', INK_SOFT, 1.8);
        fillPoly(ctx, [[-7.5, -47], [-1, -47], [-1, -38], [-6.5, -38]], '#d97706');
        // Leather tie around neck
        poly(ctx, [[-12, -20], [12, -20], [12, -14], [-12, -14]], '#7c2d12', INK_SOFT, 1.5);
        ctx.restore();
      };

      drawBlownFlask(-29, -18, 0.36, 0.78, true);
      drawBlownFlask(26, 18, 0.18, 0.88, false);

      // Flying sharp caustic droplets
      poly(ctx, [[-54, 24], [-42, 28], [-50, 38]], '#a3e635');
      poly(ctx, [[-12, 42], [-2, 34], [0, 48]], '#c084fc');
      poly(ctx, [[48, -28], [58, -38], [56, -24]], '#e879f9');
    },

    // C: Forja Geométrica — 3 angular Valéria flasks in crisp 3-tier volley cascade
    C(ctx) {
      // Angular volley trajectory line
      line(ctx, -60, -48, 52, 44, rgba('#f1c40f', 0.45), 2.0);
      ctx.save();
      ctx.translate(-38, -22);
      drawValeriaGeoFlask(ctx, 0.66, 0.28, { liqMid: '#6d28d9', liqDark: '#3b0764', liqLight: '#c084fc' });
      ctx.restore();
      ctx.save();
      ctx.translate(1, -2);
      drawValeriaGeoFlask(ctx, 0.74, 0.20, { liqMid: '#9333ea', liqDark: '#4c1d95', liqLight: '#e879f9' });
      ctx.restore();
      ctx.save();
      ctx.translate(38, 22);
      drawValeriaGeoFlask(ctx, 0.82, 0.12, { liqMid: '#a855f7', liqDark: '#581c87', liqLight: '#f5d0fe', bubble: '#bef264' });
      ctx.restore();
      squareGlint(ctx, -18, -44, 5.0, '#bef264');
      squareGlint(ctx, 54, -12, 5.2, '#fff3b0');
    },
  },

  // ----------------------------------------------------------
  // 5. potion_potency — Superposição Cáustica
  // ----------------------------------------------------------
  potion_potency: {
    // A: Selo do Tarô — Inverted alembic flask pouring drop into 3 concentric rings + spiral glyph
    A(ctx) {
      const ameth = '#c084fc';
      const lime = '#bef264';
      // 3 concentric isometric ground-crater rings
      for (const [rx, ry, col, lw] of [[66, 22, rgba(ameth, 0.52), 2.3], [48, 16, ameth, 2.7], [28, 9.5, IVORY, 2.4]]) {
        ctx.beginPath();
        ctx.ellipse(0, 44, rx, ry, 0, 0, TAU);
        ctx.strokeStyle = col;
        ctx.lineWidth = lw;
        ctx.stroke();
      }
      // Rising crisp spiral/plume caustic ticks from pool
      line(ctx, -20, 32, -26, 8, rgba(lime, 0.75), 1.8);
      line(ctx, 20, 32, 26, 8, rgba(lime, 0.75), 1.8);
      diamond(ctx, -26, 2, 4, 5, lime);
      diamond(ctx, 26, 2, 4, 5, lime);

      // Single sharp falling geometric drop
      poly(ctx, [[0, 6], [7, 24], [0, 34], [-7, 24]], lime, IVORY, 1.4);
      diamond(ctx, 0, 44, 5, 3, IVORY);

      // Inverted sleek alembic flask tilted slightly at top
      ctx.save();
      ctx.translate(0, -34);
      ctx.rotate(Math.PI);
      const body = [[-6.5, -34], [6.5, -34], [6.5, -16], [24, 14], [14, 28], [-14, 28], [-24, 14], [-6.5, -16]];
      poly(ctx, body, VOID, IVORY, 2.4);
      fillPoly(ctx, [[-12, -4], [12, -4], [20, 12], [11, 24], [-11, 24], [-20, 12]], ameth);
      poly(ctx, [[-5, -24], [5, -24], [5, -6], [-5, -6]], lime);
      line(ctx, -18, 12, 18, 12, IVORY, 1.8);
      ctx.restore();
    },

    // B: Relíquia Forjada — Shattered glass flask crashing onto wide bubbling caustic acid pool
    B(ctx) {
      // Wide irregular bubbling acid pool (violet + toxic chartreuse)
      ctx.beginPath();
      ctx.moveTo(-68, 42);
      ctx.quadraticCurveTo(-52, 22, -16, 24);
      ctx.quadraticCurveTo(18, 18, 56, 28);
      ctx.quadraticCurveTo(74, 40, 62, 54);
      ctx.quadraticCurveTo(28, 66, -18, 62);
      ctx.quadraticCurveTo(-66, 62, -68, 42);
      ctx.closePath();
      ctx.fillStyle = '#581c87';
      ctx.fill();
      ctx.strokeStyle = INK_SOFT;
      ctx.lineWidth = 2.2;
      ctx.stroke();

      // Inner chartreuse caustic melt layer
      ctx.beginPath();
      ctx.ellipse(-2, 42, 46, 13, 0, 0, TAU);
      ctx.fillStyle = '#9333ea';
      ctx.fill();
      ctx.beginPath();
      ctx.ellipse(-6, 40, 28, 7.5, -0.05, 0, TAU);
      ctx.fillStyle = '#a3e635';
      ctx.fill();
      // Hard-edge bubbles popping on pool
      for (const [bx, by, br, col] of [[-36, 36, 7, '#d8b4fe'], [32, 34, 8, '#bef264'], [-14, 30, 5.5, '#f5d0fe'], [12, 48, 5, '#bef264']]) {
        ctx.fillStyle = col;
        ctx.beginPath(); ctx.arc(bx, by, br, 0, TAU); ctx.fill();
        ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 1.6; ctx.stroke();
        ctx.fillStyle = '#ffffff';
        ctx.beginPath(); ctx.arc(bx - br * 0.3, by - br * 0.3, br * 0.25, 0, TAU); ctx.fill();
      }

      // Cracked jagged glass shards exploding from broken flask neck
      poly(ctx, [[-42, -8], [-22, -2], [-30, 14]], '#e2e8f0', INK_SOFT, 1.8);
      poly(ctx, [[32, -16], [48, -2], [30, 6]], '#cbd5e1', INK_SOFT, 1.8);
      poly(ctx, [[-24, 18], [-8, 12], [-14, 24]], '#f8fafc', INK_SOFT, 1.5);
      poly(ctx, [[16, 12], [28, 20], [12, 24]], '#e2e8f0', INK_SOFT, 1.5);

      // Shattered upper flask half tilted on impact
      ctx.save();
      ctx.translate(2, -22);
      ctx.rotate(-0.22);
      const topHalf = [[-11, -30], [11, -30], [11, -12], [30, 14], [14, 22], [4, 12], [-8, 24], [-28, 16], [-11, -12]];
      poly(ctx, topHalf, '#1e2438', INK_SOFT, 2.2);
      fillPoly(ctx, [[-14, 0], [16, -2], [26, 13], [14, 19], [4, 10], [-8, 21], [-24, 14]], '#a855f7');
      fillPoly(ctx, [[-7, -24], [-2, -24], [-14, 12], [-20, 12]], rgba('#ffffff', 0.45));
      poly(ctx, [[-14, -34], [14, -34], [14, -27], [-14, -27]], '#cbd5e1', INK_SOFT, 1.8);
      poly(ctx, [[-9, -45], [9, -45], [8, -34], [-8, -34]], '#92400e', INK_SOFT, 1.8);
      ctx.restore();

      // Jagged hard-edged rising toxic fumes
      poly(ctx, [[-44, 16], [-50, -6], [-42, -16], [-45, -2], [-37, 10]], '#bef264');
      poly(ctx, [[46, 18], [56, -8], [46, -24], [48, -6], [38, 12]], '#c084fc');
    },

    // C: Forja Geométrica — Wide octagonal layered caustic puddle + square bubbles + small flask
    C(ctx) {
      // Wide layered octagonal acid zone
      poly(ctx, octagonPts(0, 34, 68, 24, Math.PI / 8), '#4c1d95', INK_GEO, 2.4);
      poly(ctx, octagonPts(0, 34, 52, 18, Math.PI / 8), '#7e22ce', '#c084fc', 1.8);
      poly(ctx, octagonPts(0, 34, 34, 11.5, Math.PI / 8), '#a855f7', '#e879f9', 1.5);
      poly(ctx, octagonPts(0, 34, 18, 6, Math.PI / 8), '#a3e635');
      // Corner pixel-diamond bubbles rising cleanly
      squareGlint(ctx, -38, 16, 7.5, '#bef264');
      squareGlint(ctx, 40, 14, 6.5, '#e879f9');
      squareGlint(ctx, -20, 4, 5.0, '#d8b4fe');
      squareGlint(ctx, 24, 24, 5.5, '#bef264');
      squareGlint(ctx, -2, 34, 4.5, '#ffffff');
      // Stream pouring straight down from lip into puddle core
      poly(ctx, [[0, -6], [8, -6], [4.5, 34], [-2.5, 34]], '#a3e635');
      line(ctx, 2.5, -6, 1.5, 31, '#f0fdf4', 1.8);

      // Angular Valéria flask clearly tilted downward-right pouring reagent
      ctx.save();
      ctx.translate(-16, -28);
      ctx.rotate(2.42);
      drawValeriaGeoFlask(ctx, 0.76, 0, { liqMid: '#a855f7', liqDark: '#581c87', liqLight: '#f5d0fe' });
      ctx.restore();
    },
  },

  // ----------------------------------------------------------
  // 6. staff_projectiles — Esfera Adicional (NO '+' badge!)
  // ----------------------------------------------------------
  staff_projectiles: {
    // A: Selo do Tarô — Ornate scepter finial channeling 3 geometric solar orbs in constellation arc
    A(ctx) {
      const gold = '#ffd166';
      const orange = '#f97316';
      // Constellation guide arc connecting 3 orbs
      ctx.save();
      ctx.setLineDash([4, 5]);
      arcStroke(ctx, -28, 34, 78, -1.48, 0.08, rgba(gold, 0.55), 1.8);
      ctx.restore();

      // Slender gothic scepter finial rising from bottom-left
      ctx.save();
      ctx.translate(-34, 34);
      ctx.rotate(0.58);
      poly(ctx, [[-3.2, -48], [3.2, -48], [4, 40], [-4, 40]], '#94a3b8');
      poly(ctx, [[-2, -48], [0, -70], [2, -48]], IVORY);
      // Crescent cradle holding launch point
      arcStroke(ctx, 0, -52, 16, 0.15, Math.PI - 0.15, gold, 3.0);
      diamond(ctx, 0, -52, 5.5, 5.5, IVORY);
      ctx.restore();

      // 3 geometric solar orbs along arc
      const orbs = [
        [4, -46, 17.5, gold],
        [42, -12, 19.5, orange],
        [42, 40, 16.5, gold],
      ];
      for (const [ox, oy, r, col] of orbs) {
        arcStroke(ctx, ox, oy, r + 5, -0.8, 2.2, rgba(IVORY, 0.6), 1.6);
        ctx.fillStyle = VOID;
        ctx.beginPath(); ctx.arc(ox, oy, r, 0, TAU); ctx.fill();
        ctx.strokeStyle = col; ctx.lineWidth = 2.6; ctx.stroke();
        diamond(ctx, ox, oy, r * 0.52, r * 0.52, IVORY);
      }
      // Thin tarot rays linking scepter head to orbs
      line(ctx, -6, -12, 2, -33, rgba(gold, 0.45), 1.4);
      line(ctx, -6, -12, 24, -14, rgba(gold, 0.45), 1.4);
      line(ctx, -6, -12, 30, 32, rgba(gold, 0.45), 1.4);
    },

    // B: Relíquia Forjada — Triple solar comet barrage (staffRenderer.lua palette)
    B(ctx) {
      const drawComet = (hx, hy, ang, len, r) => {
        ctx.save();
        ctx.translate(hx, hy);
        ctx.rotate(ang);
        // Outer crimson flame ribbon
        ctx.beginPath();
        ctx.moveTo(0, -r * 0.95);
        ctx.quadraticCurveTo(-len * 0.45, -r * 0.65, -len, -r * 0.08);
        ctx.lineTo(-len * 0.78, 0);
        ctx.lineTo(-len * 1.04, r * 0.12);
        ctx.quadraticCurveTo(-len * 0.45, r * 0.7, 0, r * 0.95);
        ctx.closePath();
        ctx.fillStyle = '#c0392b';
        ctx.fill();
        // Mid orange body ribbon
        ctx.beginPath();
        ctx.moveTo(0, -r * 0.68);
        ctx.quadraticCurveTo(-len * 0.4, -r * 0.4, -len * 0.76, 0);
        ctx.quadraticCurveTo(-len * 0.4, r * 0.42, 0, r * 0.68);
        ctx.closePath();
        ctx.fillStyle = '#e67e22';
        ctx.fill();
        // Solar head disc
        ctx.fillStyle = '#f1c40f';
        ctx.beginPath(); ctx.arc(0, 0, r, 0, TAU); ctx.fill();
        ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 2.0; ctx.stroke();
        // Hot ivory inner crescent core
        ctx.fillStyle = IVORY;
        ctx.beginPath(); ctx.ellipse(r * 0.18, -r * 0.12, r * 0.56, r * 0.42, -0.2, 0, TAU); ctx.fill();
        // Flame crest sparks off head
        poly(ctx, [[-r * 0.3, -r * 0.9], [-r * 1.4, -r * 1.35], [-r * 0.9, -r * 0.45]], '#f1c40f');
        ctx.restore();
      };
      drawComet(44, 42, 0.25, 92, 16);
      drawComet(20, -44, -0.58, 92, 16.5);
      drawComet(50, -4, -0.18, 108, 19.5);
      // Small diamond embers
      diamond(ctx, -18, 18, 4, 4, '#ffd166');
      diamond(ctx, 4, -8, 3.5, 3.5, IVORY);
    },

    // C: Forja Geométrica — Ignis's actual flame-crowned staff + 3 faceted octagonal fire spheres
    C(ctx) {
      // Ignis angular pyro staff (diagonal bottom-left -> center)
      ctx.save();
      ctx.translate(-24, 18);
      ctx.rotate(0.50);
      poly(ctx, [[-4.2, -32], [4.2, -32], [5, 62], [-5, 62]], '#4a2c22', INK_GEO, 2.3);
      fillPoly(ctx, [[-3.5, -30], [0, -30], [0, 60], [-4.2, 60]], '#7c4d3a');
      poly(ctx, [[-6.5, -2], [6.5, -2], [6.5, 5], [-6.5, 5]], '#f1c40f', INK_GEO, 1.8);
      poly(ctx, [[-6.5, 24], [6.5, 24], [6.5, 31], [-6.5, 31]], '#f1c40f', INK_GEO, 1.8);
      // Ignis iconic trapezoidal crimson-gold head
      poly(ctx, [[-14, -30], [14, -30], [22, -52], [0, -64], [-22, -52]], '#b91c1c', INK_GEO, 2.4);
      fillPoly(ctx, [[-11, -33], [11, -33], [16, -49], [0, -58], [-16, -49]], '#e67e22');
      diamond(ctx, 0, -45, 8.5, 11, '#f1c40f', INK_GEO, 1.6);
      diamond(ctx, 0, -45, 4, 5.5, '#ffffff');
      ctx.restore();

      // 3 faceted octagonal solar spheres with thin gold equatorial rings
      const spheres = [
        [24, -44, 18],
        [46, -2, 20.5],
        [26, 42, 17],
      ];
      for (const [sx, sy, r] of spheres) {
        ctx.save();
        ctx.translate(sx, sy);
        // Back thin orbit ring
        ctx.beginPath(); ctx.ellipse(0, 0, r * 1.38, r * 0.42, -0.35, Math.PI, TAU);
        ctx.strokeStyle = '#ffd166'; ctx.lineWidth = 2.0; ctx.stroke();
        // Octagonal faceted plasma orb
        poly(ctx, octagonPts(0, 0, r, r, Math.PI / 8), '#e67e22', INK_GEO, 2.2);
        fillPoly(ctx, [[-r * 0.9, -r * 0.35], [0, -r * 0.95], [r * 0.7, -r * 0.3], [0, r * 0.15]], '#f1c40f');
        fillPoly(ctx, [[0, r * 0.15], [r * 0.7, -r * 0.3], [r * 0.9, r * 0.35], [0, r * 0.95]], '#b91c1c');
        squareGlint(ctx, -r * 0.22, -r * 0.22, r * 0.44, '#ffffff');
        // Front thin orbit ring
        ctx.beginPath(); ctx.ellipse(0, 0, r * 1.38, r * 0.42, -0.35, 0, Math.PI);
        ctx.strokeStyle = '#fff3b0'; ctx.lineWidth = 2.0; ctx.stroke();
        ctx.restore();
      }
    },
  },

  // ----------------------------------------------------------
  // 7. staff_pierce — Poder da Fênix
  // ----------------------------------------------------------
  staff_pierce: {
    // A: Selo do Tarô — Geometric Phoenix-lance slicing cleanly through 2 split diamond sigils
    A(ctx) {
      const gold = '#ffd166';
      const crim = '#e74c3c';
      // Two split target diamonds parted above & below lance axis
      for (const tx of [-18, 22]) {
        poly(ctx, [[tx, -46], [tx + 15, -14], [tx - 15, -14]], VOID, rgba(IVORY, 0.75), 2.0);
        poly(ctx, [[tx, 46], [tx + 15, 14], [tx - 15, 14]], VOID, rgba(IVORY, 0.75), 2.0);
      }

      // Stylized swept Phoenix wings behind lance
      poly(ctx, [[-12, 0], [-46, -42], [-66, -34], [-42, -10], [-62, -10], [-36, 0]], crim);
      poly(ctx, [[-12, 0], [-46, 42], [-66, 34], [-42, 10], [-62, 10], [-36, 0]], crim);
      line(ctx, -18, -6, -62, -33, gold, 2.0);
      line(ctx, -18, 6, -62, 33, gold, 2.0);

      // Razor Phoenix spear-beak slicing straight horizontally
      poly(ctx, [[-66, -3.5], [30, -5], [22, -16], [70, 0], [22, 16], [30, 5], [-66, 3.5]], gold);
      poly(ctx, [[-50, -1.8], [32, -2], [30, -7], [58, 0], [30, 7], [32, 2], [-50, 1.8]], IVORY);
      diamond(ctx, -14, 0, 8, 8, VOID, gold, 2.2);
      diamond(ctx, -14, 0, 3.2, 3.2, IVORY);
    },

    // B: Relíquia Forjada — Blazing winged fire-comet punching clean through 2 obsidian shield plates
    B(ctx) {
      // Two shattered dark obsidian plates (tilted back/forth as blown apart)
      poly(ctx, [[-26, -58], [-8, -50], [-12, -12], [-28, -18]], '#1e293b', '#64748b', 2.0);
      poly(ctx, [[-28, 18], [-12, 12], [-8, 50], [-26, 58]], '#1e293b', '#475569', 2.0);
      poly(ctx, [[12, -52], [30, -42], [24, -12], [8, -16]], '#334155', '#94a3b8', 2.0);
      poly(ctx, [[8, 16], [24, 12], [30, 42], [12, 52]], '#1e293b', '#64748b', 2.0);

      // Blazing crimson-gold phoenix flame plumes trailing back
      ctx.beginPath();
      ctx.moveTo(-6, -8);
      ctx.lineTo(-56, -44);
      ctx.lineTo(-42, -18);
      ctx.lineTo(-68, -20);
      ctx.lineTo(-46, 0);
      ctx.lineTo(-68, 20);
      ctx.lineTo(-42, 18);
      ctx.lineTo(-56, 44);
      ctx.lineTo(-6, 8);
      ctx.closePath();
      ctx.fillStyle = '#c0392b';
      ctx.fill();

      fillPoly(ctx, [[-12, -6], [-48, -28], [-38, -8], [-58, 0], [-38, 8], [-48, 28], [-12, 6]], '#f59e0b');

      // Sculpted razor fire-comet head punching out right
      poly(ctx, [[-34, -8], [28, -8], [20, -22], [72, 0], [20, 22], [28, 8], [-34, 8]], '#e67e22', INK_SOFT, 2.0);
      fillPoly(ctx, [[-28, -4.5], [29, -4.5], [27, -12], [62, 0], [27, 12], [29, 4.5], [-28, 4.5]], '#ffd166');
      fillPoly(ctx, [[-16, -2], [36, -2], [54, 0], [36, 2], [-16, 2]], IVORY);

      // Flying obsidian stone chips & white-hot embers
      poly(ctx, [[42, -32], [54, -40], [50, -26]], '#475569', '#94a3b8', 1.2);
      poly(ctx, [[40, 34], [52, 28], [48, 42]], '#334155', '#94a3b8', 1.2);
      diamond(ctx, 56, -18, 4, 7, IVORY);
      diamond(ctx, 56, 22, 3.5, 6, '#ffd166');
    },

    // C: Forja Geométrica — Linear solar diamond lance impaling 2 split hexagonal targets
    C(ctx) {
      // 2 split hexagonal targets cleanly separated by beam
      for (const [hx, col] of [[-18, '#94a3b8'], [20, '#cbd5e1']]) {
        poly(ctx, [[hx - 14, -10], [hx - 14, -30], [hx, -38], [hx + 14, -30], [hx + 14, -10]], '#1e293b', col, 2.4);
        poly(ctx, [[hx - 14, 10], [hx + 14, 10], [hx + 14, 30], [hx, 38], [hx - 14, 30]], '#1e293b', col, 2.4);
      }
      // Twin angular phoenix flame wings
      poly(ctx, [[-26, -8], [-58, -38], [-38, -28], [-64, -16], [-38, -8]], '#e67e22', INK_GEO, 2.0);
      fillPoly(ctx, [[-32, -8], [-50, -30], [-36, -12]], '#f1c40f');
      poly(ctx, [[-26, 8], [-58, 38], [-38, 28], [-64, 16], [-38, 8]], '#e67e22', INK_GEO, 2.0);
      fillPoly(ctx, [[-32, 8], [-50, 30], [-36, 12]], '#f1c40f');

      // Faceted linear diamond solar lance
      poly(ctx, [[-68, -6], [28, -7], [28, -18], [72, 0], [28, 18], [28, 7], [-68, 6]], '#f1c40f', INK_GEO, 2.4);
      fillPoly(ctx, [[-64, 0], [68, 0], [28, -14], [28, -4.5], [-64, -4.5]], '#fff8d6');
      fillPoly(ctx, [[-64, 0], [68, 0], [28, 14], [28, 4.5], [-64, 4.5]], '#e67e22');
      line(ctx, -56, 0, 62, 0, '#ffffff', 2.2);

      // Pixel-diamond spark ticks
      squareGlint(ctx, 42, -26, 5.5, '#fff3b0');
      squareGlint(ctx, 44, 28, 4.8, '#e67e22');
      squareGlint(ctx, -4, -22, 4.2, '#ffffff');
    },
  },

  // ----------------------------------------------------------
  // 8. sword_extra — Lâmina Adicional (NO '+' badge!)
  // ----------------------------------------------------------
  sword_extra: {
    // A: Selo do Tarô — Symmetrical upward fan of 3 slender astral blades
    A(ctx) {
      const cyan = '#00f5d4';
      const gold = '#ffd166';
      const drawTarotBlade = (x, y, rot, sc, bright) => {
        ctx.save();
        ctx.translate(x, y);
        ctx.rotate(rot);
        ctx.scale(sc, sc);
        // Slender double-edged blade
        poly(ctx, [[0, -64], [7.5, -42], [5.5, 22], [-5.5, 22], [-7.5, -42]], bright ? IVORY : cyan);
        // Negative-space central fuller
        line(ctx, 0, -46, 0, 14, VOID, 2.0);
        // Razor-thin crescent gold crossguard
        ctx.beginPath();
        ctx.moveTo(-20, 16);
        ctx.quadraticCurveTo(0, 28, 20, 16);
        ctx.strokeStyle = bright ? gold : rgba(gold, 0.78);
        ctx.lineWidth = 3.0;
        ctx.stroke();
        // Handle & pommel diamond
        line(ctx, 0, 23, 0, 44, bright ? IVORY : cyan, 3.0);
        diamond(ctx, 0, 49, 4.2, 6, gold);
        ctx.restore();
      };
      drawTarotBlade(-24, 14, -0.44, 0.86, false);
      drawTarotBlade(24, 14, 0.44, 0.86, false);
      drawTarotBlade(0, -4, 0, 1.0, true);
      // Connecting subtle horizontal arc near guards
      arcStroke(ctx, 0, 40, 48, Math.PI * 1.18, Math.PI * 1.82, rgba(cyan, 0.35), 1.6);
    },

    // B: Relíquia Forjada — Solid silver-cyan foreground sword + 2 spectral phantom blades behind
    B(ctx) {
      const drawBladeSilhouette = (x, y, rot, sc, fill, rim) => {
        ctx.save();
        ctx.translate(x, y);
        ctx.rotate(rot);
        ctx.scale(sc, sc);
        poly(ctx, [[0, -64], [10, -40], [8, 20], [-8, 20], [-10, -40]], fill, rim, 1.8);
        poly(ctx, [[-22, 16], [22, 16], [14, 24], [-14, 24]], fill, rim, 1.6);
        poly(ctx, [[-3.5, 24], [3.5, 24], [3.5, 48], [-3.5, 48]], fill, rim, 1.4);
        ctx.restore();
      };
      // Two staggered spectral phantom blades flying diagonally behind (clear 3-sword read!)
      drawBladeSilhouette(-35, -14, 0.76, 0.80, rgba('#38bdf8', 0.36), '#bae6fd');
      drawBladeSilhouette(29, 20, 0.76, 0.80, rgba('#818cf8', 0.36), '#ddd6fe');

      // Solid forged silver-cyan astral sword in foreground (45°)
      ctx.save();
      ctx.translate(0, 0);
      ctx.rotate(0.76);
      poly(ctx, [[0, -66], [11, -42], [9, 20], [-9, 20], [-11, -42]], '#0284c7', INK_SOFT, 2.2);
      fillPoly(ctx, [[0, -63], [0, 18], [-7.5, 18], [-9.2, -41]], '#e0faff');
      fillPoly(ctx, [[0, -63], [9.2, -41], [7.5, 18], [0, 18]], '#0ea5e9');
      line(ctx, 0, -54, 0, 16, '#0c4a6e', 1.8);
      line(ctx, -4, -46, -4, -8, '#ffffff', 2.0);
      // Swept gold crossguard
      poly(ctx, [[-26, 13], [-10, 18], [0, 13], [10, 18], [26, 13], [17, 25], [0, 29], [-17, 25]], '#d9a441', INK_SOFT, 2.0);
      fillPoly(ctx, [[-22, 15], [0, 14.5], [0, 22], [-15, 22]], '#fef08a');
      diamond(ctx, 0, 20, 4.5, 5.5, '#00f5d4', INK_SOFT, 1.4);
      // Handle & pommel
      poly(ctx, [[-4.5, 26], [4.5, 26], [4.5, 50], [-4.5, 50]], '#1e293b', INK_SOFT, 2.0);
      poly(ctx, [[0, 48], [8, 55], [0, 64], [-8, 55]], '#d9a441', INK_SOFT, 1.8);
      ctx.restore();
    },

    // C: Forja Geométrica — 3 angular Kael spirit-blades flying in parallel diagonal attack echelon
    C(ctx) {
      ctx.save();
      ctx.translate(-30, -18);
      drawKaelGeoSword(ctx, 0.72, 0.78, { mid: '#0284c7', light: '#bae6fd', dark: '#0c4a6e' });
      ctx.restore();
      ctx.save();
      ctx.translate(28, 18);
      drawKaelGeoSword(ctx, 0.72, 0.78, { mid: '#8b5cf6', light: '#e9d5ff', dark: '#4c1d95', gem: '#e879f9' });
      ctx.restore();
      ctx.save();
      ctx.translate(0, 0);
      drawKaelGeoSword(ctx, 0.88, 0.78, { mid: '#06b6d4', light: '#ecfeff', dark: '#0e7490', gem: '#00f5d4' });
      ctx.restore();
    },
  },

  // ----------------------------------------------------------
  // 9. sword_speed — Gume Astral
  // ----------------------------------------------------------
  sword_speed: {
    // A: Selo do Tarô — Sleek elongated blade piercing 2 crisp elliptical sonic Mach rings
    A(ctx) {
      const cyan = '#00f5d4';
      ctx.save();
      ctx.rotate(0.76);
      // Back halves of 2 elliptical Mach shock rings
      for (const [ry, rx, rr, a] of [[18, 36, 12, 0.75], [-16, 26, 9, 0.95]]) {
        ctx.beginPath(); ctx.ellipse(0, ry, rx, rr, 0, Math.PI, TAU);
        ctx.strokeStyle = rgba(cyan, a); ctx.lineWidth = 2.4; ctx.stroke();
      }
      // Ultra-sleek elongated astral blade
      poly(ctx, [[0, -78], [8, -48], [6, 28], [-6, 28], [-8, -48]], IVORY);
      line(ctx, 0, -64, 0, 22, VOID, 2.0);
      // Delicate gold crossguard & pommel
      poly(ctx, [[-19, 24], [19, 24], [10, 32], [-10, 32]], '#ffd166');
      line(ctx, 0, 32, 0, 56, cyan, 3.0);
      diamond(ctx, 0, 62, 4.5, 6.5, '#ffd166');
      // Front halves of Mach shock rings (overlapping blade!)
      for (const [ry, rx, rr, col] of [[18, 36, 12, cyan], [-16, 26, 9, IVORY]]) {
        ctx.beginPath(); ctx.ellipse(0, ry, rx, rr, 0, 0, Math.PI);
        ctx.strokeStyle = col; ctx.lineWidth = 2.6; ctx.stroke();
      }
      ctx.restore();
    },

    // B: Relíquia Forjada — Extreme diagonal corner-to-corner thrust + wind-shear ribbon & streaks
    B(ctx) {
      // Razor wind-shear slash ribbons sweeping corner-to-corner
      ctx.beginPath();
      ctx.moveTo(-74, 52);
      ctx.quadraticCurveTo(-20, 6, 46, -54);
      ctx.quadraticCurveTo(6, 4, -48, 66);
      ctx.closePath();
      ctx.fillStyle = '#06b6d4';
      ctx.fill();
      line(ctx, -68, 34, -4, -28, '#e0faff', 2.8);
      line(ctx, -38, 68, 26, 4, '#67e8f9', 2.4);
      line(ctx, -58, 16, -12, -28, rgba(IVORY, 0.78), 1.8);

      // Sleek speed blade cutting corner-to-corner
      ctx.save();
      ctx.translate(10, -8);
      ctx.rotate(0.78);
      poly(ctx, [[0, -68], [11.5, -42], [9, 24], [-9, 24], [-11.5, -42]], '#0284c7', INK_SOFT, 2.2);
      fillPoly(ctx, [[0, -65], [0, 22], [-7.5, 22], [-9.5, -41]], '#ffffff');
      fillPoly(ctx, [[0, -65], [9.5, -41], [7.5, 22], [0, 22]], '#00f5d4');
      // Guard & hilt
      poly(ctx, [[-24, 20], [24, 20], [16, 29], [-16, 29]], '#cbd5e1', INK_SOFT, 2.0);
      diamond(ctx, 0, 24, 4.5, 5.5, '#00f5d4', INK_SOFT, 1.4);
      poly(ctx, [[-4.2, 29], [4.2, 29], [4.2, 52], [-4.2, 52]], '#1e293b', INK_SOFT, 2.0);
      poly(ctx, [[0, 50], [7.5, 56], [0, 65], [-7.5, 56]], '#e2e8f0', INK_SOFT, 1.8);
      ctx.restore();

      // Speed tip spark diamond
      star4(ctx, 56, -54, 12, 3.2, '#ffffff');
    },

    // C: Forja Geométrica — Kael blade leading front-right with 2 stepped indigo afterimage silhouettes
    C(ctx) {
      // Back afterimage 2 (deep violet-indigo)
      ctx.save();
      ctx.translate(-34, 28);
      ctx.rotate(0.78);
      poly(ctx, [[0, -56], [9.5, -36], [7.5, 16], [-7.5, 16], [-9.5, -36]], rgba('#5b21b6', 0.72), '#a78bfa', 2.0);
      poly(ctx, [[-19, 14], [19, 14], [13, 22], [-13, 22]], rgba('#5b21b6', 0.72), '#a78bfa', 1.8);
      ctx.restore();

      // Mid afterimage 1 (brighter cyan-indigo)
      ctx.save();
      ctx.translate(-14, 12);
      ctx.rotate(0.78);
      poly(ctx, [[0, -60], [10, -38], [8, 17], [-8, 17], [-10, -38]], rgba('#0284c7', 0.74), '#7dd3fc', 2.2);
      poly(ctx, [[-21, 14], [21, 14], [15, 23], [-15, 23]], rgba('#4f46e5', 0.74), '#c4b5fd', 2.0);
      ctx.restore();

      // Lead Kael crystal blade
      ctx.save();
      ctx.translate(10, -8);
      drawKaelGeoSword(ctx, 0.94, 0.78, { light: '#ffffff', mid: '#00f5d4', dark: '#0284c7' });
      ctx.restore();

      // Crisp square flight trail pixels
      squareGlint(ctx, -46, 46, 5.5, '#8b5cf6');
      squareGlint(ctx, -56, 28, 4.2, '#38bdf8');
      squareGlint(ctx, -28, 56, 4.2, '#67e8f9');
    },
  },

  // ----------------------------------------------------------
  // 10. hammer_crush — Fenda Sísmica
  // ----------------------------------------------------------
  hammer_crush: {
    // A: Selo do Tarô — Front-facing hammer head anchored at apex of 3 symmetrical golden fissures
    A(ctx) {
      const gold = '#ffd166';
      const amber = '#d97706';
      // 3 crisp symmetrical geometric ground fissures radiating upward/outward in a cone
      poly(ctx, [[0, 18], [-8, -12], [-2, -16], [-18, -50], [-8, -46], [2, -22], [8, -18], [-4, 18]], amber);
      poly(ctx, [[0, 18], [-16, 4], [-22, 10], [-60, -18], [-54, -8], [-26, 18], [-18, 12], [-4, 24]], gold);
      poly(ctx, [[0, 18], [16, 4], [22, 10], [60, -18], [54, -8], [26, 18], [18, 12], [4, 24]], gold);
      // Central blazing fissure vertical ray
      poly(ctx, [[-4, 14], [0, -68], [4, 14]], IVORY);

      // Clean geometric front-facing warhammer crest anchored at bottom-center apex
      poly(ctx, [[-34, 18], [34, 18], [38, 24], [38, 44], [34, 50], [-34, 50], [-38, 44], [-38, 24]], VOID, gold, 2.8);
      poly(ctx, [[-26, 23], [26, 23], [26, 45], [-26, 45]], gold);
      // Engraved hollow cross in hammer face
      poly(ctx, [[-3, 27], [3, 27], [3, 41], [-3, 41]], VOID);
      poly(ctx, [[-11, 31], [11, 31], [11, 37], [-11, 37]], VOID);
      // Short handle stump anchoring base
      poly(ctx, [[-5, 50], [5, 50], [6, 68], [-6, 68]], '#cbd5e1');
    },

    // B: Relíquia Forjada — Heavy paladin maul striking dark basalt stone, molten-amber fault + rock slabs
    B(ctx) {
      // Dark cracked basalt slabs heaving outward
      poly(ctx, [[-68, 42], [-44, 26], [-18, 34], [-24, 54], [-60, 58]], '#1e293b', '#475569', 2.0);
      fillPoly(ctx, [[-44, 26], [-18, 34], [-22, 40], [-42, 33]], '#64748b');

      poly(ctx, [[18, 34], [46, 24], [70, 42], [60, 58], [22, 54]], '#1e293b', '#475569', 2.0);
      fillPoly(ctx, [[18, 34], [46, 24], [44, 32], [22, 40]], '#64748b');

      // Jagged molten-amber fault fissure erupting through ground
      poly(ctx, [[-58, 52], [-26, 36], [-8, 46], [0, 30], [10, 46], [28, 34], [58, 52], [26, 60], [0, 48], [-28, 60]], '#ea580c', INK_SOFT, 1.8);
      poly(ctx, [[-34, 48], [-12, 38], [0, 34], [14, 38], [34, 48], [0, 46]], '#ffd166');
      fillPoly(ctx, [[-12, 42], [0, 36], [12, 42], [0, 45]], IVORY);

      // Flying basalt chips
      poly(ctx, [[-50, 8], [-40, -6], [-34, 8]], '#475569', '#94a3b8', 1.4);
      poly(ctx, [[52, 6], [42, -8], [36, 10]], '#334155', '#94a3b8', 1.4);

      // Heavy forged maul tilted 3/4 slamming straight down
      ctx.save();
      ctx.translate(2, -16);
      ctx.rotate(-0.18);
      poly(ctx, [[-5.5, -52], [5.5, -52], [6.5, 42], [-6.5, 42]], '#4b3123', INK_SOFT, 2.2);
      fillPoly(ctx, [[-4.5, -50], [0, -50], [0, 40], [-5.2, 40]], '#7c553b');
      // Hammer head slammed down
      const cy = 22;
      poly(ctx, [[-34, cy - 22], [34, cy - 22], [40, cy - 14], [40, cy + 14], [34, cy + 22], [-34, cy + 22], [-40, cy + 14], [-40, cy - 14]], '#475569', INK_SOFT, 2.4);
      fillPoly(ctx, [[-32, cy - 20], [32, cy - 20], [36, cy - 12], [-36, cy - 12]], '#94a3b8');
      fillPoly(ctx, [[-34, cy + 10], [34, cy + 10], [32, cy + 20], [-32, cy + 20]], '#1e293b');
      // Gold impact flanges catching molten glow from below
      poly(ctx, [[-42, cy - 16], [-28, cy - 20], [-28, cy + 20], [-42, cy + 16]], '#d9a441', INK_SOFT, 2.0);
      poly(ctx, [[28, cy - 20], [42, cy - 16], [42, cy + 16], [28, cy + 20]], '#b45309', INK_SOFT, 2.0);
      // Center illuminated amber cross emblem
      line(ctx, 0, cy - 10, 0, cy + 10, '#ffd166', 4.0);
      line(ctx, -8, cy - 1, 8, cy - 1, '#ffd166', 4.0);
      ctx.restore();
    },

    // C: Forja Geométrica — Roland's hammer slamming vertex of frontal 60° cone of 3 faceted fissures
    C(ctx) {
      // Frontal 60° cone subtle guide outline (Roland's AOE shape!)
      poly(ctx, [[0, 26], [-56, -54], [56, -54]], rgba('#f1c40f', 0.10), rgba('#f1c40f', 0.42), 1.6);

      // 3 sharp faceted golden seismic fissures expanding outward in cone
      const drawCrack = (tx, ty, w) => {
        const dx = tx, dy = ty - 24;
        const len = Math.hypot(dx, dy);
        const nx = -dy / len, ny = dx / len;
        poly(ctx, [
          [0, 24],
          [dx * 0.42 + nx * w, 24 + dy * 0.42 + ny * w],
          [dx * 0.38 - nx * w * 0.3, 24 + dy * 0.38 - ny * w * 0.3],
          [tx, ty],
          [dx * 0.62 - nx * w, 24 + dy * 0.62 - ny * w],
          [dx * 0.56 + nx * w * 0.3, 24 + dy * 0.56 + ny * w * 0.3],
        ], '#e67e22', INK_GEO, 1.8);
        line(ctx, 0, 24, tx * 0.85, 24 + (ty - 24) * 0.85, '#fff3b0', 2.0);
      };
      drawCrack(-48, -50, 9.5);
      drawCrack(0, -66, 10.5);
      drawCrack(48, -50, 9.5);

      // Roland's blocky hammer slamming straight onto vertex
      ctx.save();
      ctx.translate(0, 22);
      drawRolandGeoHammer(ctx, 0.86, 0, {});
      ctx.restore();
    },
  },

  // ----------------------------------------------------------
  // 11. hammer_impact — Golpe Demolidor
  // ----------------------------------------------------------
  hammer_impact: {
    // A: Selo do Tarô — Monumental upright consecrated warhammer crest over 4-point impact star
    A(ctx) {
      const gold = '#ffd166';
      const steel = '#cbd5e1';
      // Crisp 4-point geometric impact diamond star behind hammer head
      star4(ctx, 0, -24, 68, 22, VOID, rgba(gold, 0.72), 2.4);
      star4(ctx, 0, -24, 52, 14, rgba('#f59e0b', 0.28));

      // Monumental upright warhammer silhouette
      poly(ctx, [[-4.5, -6], [4.5, -6], [6, 60], [-6, 60]], steel);
      poly(ctx, [[-8, 56], [8, 56], [0, 72]], gold);
      // Heavy crown finial
      poly(ctx, [[-11, -50], [0, -70], [11, -50]], gold);
      // Bold symmetrical hammer block (slate body so silhouette holds mass at 22px)
      poly(ctx, [[-38, -48], [38, -48], [46, -38], [46, -12], [38, -2], [-38, -2], [-46, -12], [-46, -38]], '#2b364d', IVORY, 2.8);
      // Carved golden side bands & cross cutout
      fillPoly(ctx, [[-37, -42], [-28, -42], [-28, -8], [-37, -8]], gold);
      fillPoly(ctx, [[28, -42], [37, -42], [37, -8], [28, -8]], gold);
      diamond(ctx, 0, -25, 11, 14, gold);
      line(ctx, 0, -35, 0, -15, VOID, 2.8);
      line(ctx, -6, -25, 6, -25, VOID, 2.8);
    },

    // B: Relíquia Forjada — Heavy warhammer mid-downswing curved arc into jagged impact burst
    B(ctx) {
      // Fierce hard-edged curved downswing swoop arc (top-left -> lower-right)
      ctx.beginPath();
      ctx.moveTo(-62, -26);
      ctx.quadraticCurveTo(-24, -74, 42, -32);
      ctx.quadraticCurveTo(64, -14, 56, 22);
      ctx.quadraticCurveTo(38, -10, 14, -26);
      ctx.quadraticCurveTo(-26, -50, -62, -26);
      ctx.closePath();
      ctx.fillStyle = '#d97706';
      ctx.fill();
      ctx.beginPath();
      ctx.moveTo(-48, -36);
      ctx.quadraticCurveTo(6, -66, 48, -8);
      ctx.strokeStyle = IVORY;
      ctx.lineWidth = 2.6;
      ctx.stroke();

      // Jagged asymmetric golden impact burst at lower-right
      const bx = 30, by = 34;
      poly(ctx, [
        [bx - 22, by + 6], [bx - 42, by + 24], [bx - 10, by + 20],
        [bx - 4, by + 40], [bx + 10, by + 22], [bx + 42, by + 26],
        [bx + 20, by + 6], [bx + 42, by -14], [bx + 14, by - 8],
        [bx + 12, by - 28], [bx - 6, by - 8],
      ], '#f59e0b', INK_SOFT, 1.8);
      poly(ctx, [
        [bx - 10, by + 6], [bx - 24, by + 16], [bx - 2, by + 14],
        [bx + 4, by + 26], [bx + 12, by + 14], [bx + 26, by + 14],
        [bx + 14, by + 2],
      ], IVORY);

      // Heavy forged warhammer crashing diagonally down into burst (face hits burst core cleanly)
      ctx.save();
      ctx.translate(4, 0);
      ctx.rotate(-0.84);
      poly(ctx, [[-5.5, -56], [5.5, -56], [6.5, 16], [-6.5, 16]], '#4b3123', INK_SOFT, 2.2);
      fillPoly(ctx, [[-4.5, -54], [0, -54], [0, 14], [-5.2, 14]], '#7c553b');
      const cy = 22;
      poly(ctx, [[-36, cy - 22], [36, cy - 22], [42, cy - 14], [42, cy + 14], [36, cy + 22], [-36, cy + 22], [-42, cy + 14], [-42, cy - 14]], '#475569', INK_SOFT, 2.4);
      fillPoly(ctx, [[-34, cy - 20], [34, cy - 20], [38, cy - 12], [-38, cy - 12]], '#94a3b8');
      fillPoly(ctx, [[-34, cy + 8], [34, cy + 8], [32, cy + 20], [-32, cy + 20]], '#1e293b');
      poly(ctx, [[-44, cy - 16], [-30, cy - 20], [-30, cy + 20], [-44, cy + 16]], '#ffd166', INK_SOFT, 2.0);
      poly(ctx, [[30, cy - 20], [44, cy - 16], [44, cy + 16], [30, cy + 20]], '#d9a441', INK_SOFT, 2.0);
      line(ctx, 0, cy - 10, 0, cy + 10, '#fff3b0', 3.6);
      line(ctx, -8, cy - 1, 8, cy - 1, '#fff3b0', 3.6);
      ctx.restore();
    },

    // C: Forja Geométrica — Close-up oblique Roland hammer inside clean octagonal shockwave corona
    C(ctx) {
      // Clean angular shockwave corona radiating behind head
      const spikes = 8;
      for (let i = 0; i < spikes; i++) {
        const a = i * (TAU / spikes) + 0.25;
        ctx.save();
        ctx.rotate(a);
        const len = i % 2 === 0 ? 74 : 60;
        poly(ctx, [[34, -7.5], [len, 0], [34, 7.5]], i % 2 === 0 ? '#f1c40f' : '#e67e22', INK_GEO, 1.8);
        fillPoly(ctx, [[36, -3], [len - 7, 0], [36, 3]], '#fff8d6');
        ctx.restore();
      }
      // Subtle outer octagon guide ring behind hammer
      strokePoly(ctx, octagonPts(0, 0, 38, 38, Math.PI / 8), rgba('#f1c40f', 0.55), 2.0);
      // Close-up angled Roland hammer dominating center
      ctx.save();
      ctx.translate(4, 16);
      drawRolandGeoHammer(ctx, 1.12, 0.56, {});
      ctx.restore();
      // Crisp square spark ticks
      squareGlint(ctx, -48, -42, 5.5, '#ffffff');
      squareGlint(ctx, 50, 38, 5.0, '#fff3b0');
    },
  },
};
