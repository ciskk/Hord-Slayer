// Hord Slayer — Card Icons Review: Batch 3 (7 Pactos Proibidos × 3 directions = 21 icons)
// NO repetitive dark purple spiky octagonal coasters! Every icon stands freely on levelUpModal's cursed pedestal.
// Safe frame: centered at (0,0) in 192x192 cell, all art strictly within [-78, +78].

export const BATCH3_META = [
  {
    index: 23,
    id: 'destiny_berserker',
    title: 'Pacto do Berserker',
    badge: 'Pacto Proibido',
    rarity: 'card-cursed',
    desc: '+65 p.p. dano global  •  −50% vida máxima (mín. 35)',
    captionA: 'Coração gótico partido ao meio por montante vertical',
    captionB: 'Coração carmesim rachado por cutelo serrilhado + cacos',
    captionC: 'Coração de cristal (pickups) partido por lâmina rubro-ouro',
  },
  {
    index: 24,
    id: 'destiny_titan',
    title: 'Coração de Titã',
    badge: 'Pacto Proibido',
    rarity: 'card-cursed',
    desc: '+195 vida máxima e atual  •  −30% velocidade de movimento',
    captionA: 'Coração esmeralda preso por correntes e âncora fina',
    captionB: 'Coração de pedra/jade acorrentado a peso de ferro',
    captionC: 'Coração facetado esmeralda com cintas e âncora de aço',
  },
  {
    index: 25,
    id: 'destiny_arcane_frenzy',
    title: 'Tormenta Arcana',
    badge: 'Pacto Proibido',
    rarity: 'card-cursed',
    desc: '−30% recarga armas  •  −50% invuln. e +25% dano sofrido',
    captionA: 'Roda arcana fraturada por raio magenta-branco',
    captionB: 'Anel/broquel de obsidiana rompendo em tempestade elétrica',
    captionC: 'Engrenagem ametista rachada em carmesim com raio',
  },
  {
    index: 26,
    id: 'destiny_midas',
    title: 'Cobiça Maldita de Midas',
    badge: 'Pacto Proibido',
    rarity: 'card-cursed',
    desc: 'Ouro ×2 e +150 coleta  •  +30% dano recebido',
    captionA: 'Coroa dourada partida gotejando rubi sobre moeda',
    captionB: 'Coroa espinhosa amaldiçoada segurando moeda rachada',
    captionC: 'Moeda 3D real rachada em sangue sob coroa facetada',
  },
  {
    index: 27,
    id: 'destiny_executioner',
    title: 'Olho do Algoz',
    badge: 'Pacto Proibido',
    rarity: 'card-cursed',
    desc: '+35 p.p. crít. e +0,70× dano crít.  •  −40% não crítico',
    captionA: 'Olho gótico de precisão com pupila em adaga e mira',
    captionB: 'Olho predador carmesim com cicatriz diagonal e fenda',
    captionC: 'Olho angular facetado em rubi com fenda ouro e chevrons',
  },
  {
    index: 28,
    id: 'destiny_spectral',
    title: 'Dança Espectral',
    badge: 'Pacto Proibido',
    rarity: 'card-cursed',
    desc: '+35% velocidade mov.  •  −60% cura de itens e poções',
    captionA: 'Asa espectral fina sobre gota de vida partida',
    captionB: 'Asa fantasma violeta-ciano sobre frasco/gota estilhaçada',
    captionC: 'Asa cristal ciano/ametista sobre gota verde-rubro fendida',
  },
  {
    index: 29,
    id: 'destiny_temporal_rift',
    title: 'Fenda Temporal',
    badge: 'Pacto Proibido',
    rarity: 'card-cursed',
    desc: '−40% recarga da suprema  •  −25 p.p. dano global',
    captionA: 'Rasgo diagonal partindo espada esguia + marcas de hora',
    captionB: 'Fenda espaço-tempo quebrando espada em metades + cacos',
    captionC: 'Espada facetada cindida por raio violeta-ciano e ticks',
  },
];

const TAU = Math.PI * 2;
const INK_SOFT = '#0f1421';
const INK_GEO = '#0d121f';
const IVORY = '#fff6df';
const VOID = '#0b0714';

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

function diamond(ctx, x, y, rx, ry, fill, stroke = null, lw = 1.6) {
  poly(ctx, [[x, y - ry], [x + rx, y], [x, y + ry], [x - rx, y]], fill, stroke, lw);
}

function squareGlint(ctx, x, y, s, color = IVORY) {
  ctx.fillStyle = color;
  ctx.fillRect(x - s * 0.5, y - s * 0.5, s, s);
}

function arcStroke(ctx, x, y, r, a0, a1, stroke, lw = 2.4, ccw = false) {
  ctx.beginPath();
  ctx.arc(x, y, r, a0, a1, ccw);
  ctx.strokeStyle = stroke;
  ctx.lineWidth = lw;
  ctx.stroke();
}

function gearPts(teeth, ro, ri) {
  const pts = [];
  const step = TAU / (teeth * 2);
  for (let i = 0; i < teeth * 2; i++) {
    const a = i * step;
    const r = i % 2 === 0 ? ro : ri;
    pts.push([Math.cos(a - step * 0.28) * r, Math.sin(a - step * 0.28) * r]);
    pts.push([Math.cos(a + step * 0.28) * r, Math.sin(a + step * 0.28) * r]);
  }
  return pts;
}

// Smooth split/whole heart helper
function drawHeartHalf(ctx, dir, offsetX, offsetY, fill, stroke, lw = 2.2) {
  ctx.save();
  ctx.translate(offsetX * dir, offsetY);
  ctx.beginPath();
  ctx.moveTo(0, 42);
  ctx.lineTo(dir * -4, 24);
  ctx.lineTo(dir * 3, 10);
  ctx.lineTo(dir * -4, -6);
  ctx.lineTo(0, -22);
  ctx.bezierCurveTo(dir * 8, -44, dir * 48, -44, dir * 48, -6);
  ctx.bezierCurveTo(dir * 48, 18, dir * 24, 30, 0, 42);
  ctx.closePath();
  ctx.fillStyle = fill;
  ctx.fill();
  if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = lw; ctx.stroke(); }
  ctx.restore();
}

// Authentic pickupsRenderer.lua 8-point crystal heart (whole or split diagonally)
function drawFacetedHeartWhole(ctx, cx, cy, sc, cTL, cTR, cBL, cBR, stroke = INK_GEO) {
  ctx.save();
  ctx.translate(cx, cy);
  ctx.scale(sc, sc);
  const p = [
    [0, -19], [-20, -36], [-40, -19], [-35, 6],
    [0, 40], [35, 6], [40, -19], [20, -36],
  ];
  fillPoly(ctx, [[0, -1], p[2], p[1], p[0]], cTL);
  fillPoly(ctx, [[0, -1], p[0], p[7], p[6]], cTR);
  fillPoly(ctx, [[0, -1], p[4], p[3], p[2]], cBL);
  fillPoly(ctx, [[0, -1], p[6], p[5], p[4]], cBR);
  strokePoly(ctx, p, stroke, 2.4);
  fillPoly(ctx, [[-18, -26], [-11, -21], [-15, -14], [-22, -19]], '#ffffff');
  ctx.restore();
}

export const DRAWERS_BATCH3 = {
  // ----------------------------------------------------------
  // 23. destiny_berserker — Pacto do Berserker
  // ----------------------------------------------------------
  destiny_berserker: {
    A(ctx) {
      // Clean gothic crimson-and-ivory heart split vertically straight down the center
      drawHeartHalf(ctx, -1, 10, 6, '#e11d48', IVORY, 2.2);
      drawHeartHalf(ctx, 1, 10, 6, '#9f1239', IVORY, 2.2);
      // Upright razor greatsword splitting the heart
      poly(ctx, [[0, -54], [6.5, -34], [5.5, 58], [0, 70], [-5.5, 58], [-6.5, -34]], IVORY);
      line(ctx, 0, -44, 0, 62, '#e11d48', 2.2);
      poly(ctx, [[-22, -32], [22, -32], [14, -24], [-14, -24]], '#ffd166');
      poly(ctx, [[-3.5, -54], [3.5, -54], [3.5, -32], [-3.5, -32]], '#cbd5e1');
      diamond(ctx, 0, -58, 5, 6, '#ffd166');
    },

    B(ctx) {
      // Cracked crimson war-heart violently cleaved diagonally in two
      ctx.save();
      ctx.translate(-10, 12); ctx.rotate(-0.18);
      drawHeartHalf(ctx, -1, 2, 0, '#dc2626', INK_SOFT, 2.2);
      fillPoly(ctx, [[-36, -8], [-22, -30], [-10, -18], [-18, 2]], '#ff7675');
      ctx.restore();

      ctx.save();
      ctx.translate(12, 6); ctx.rotate(0.20);
      drawHeartHalf(ctx, 1, 2, 0, '#881337', INK_SOFT, 2.2);
      fillPoly(ctx, [[34, -8], [22, -28], [10, -16], [18, 0]], '#e11d48');
      ctx.restore();

      // Brutal serrated dark-steel & glowing-red berserker cleaver slashing diagonally through
      ctx.save();
      ctx.rotate(0.56);
      poly(ctx, [[-11, -34], [11, -34], [12, 22], [0, 56], [-12, 22]], '#475569', INK_SOFT, 2.2);
      fillPoly(ctx, [[-9, -32], [0, -32], [0, 50], [-9, 21]], '#cbd5e1');
      // Serrated glowing-red blood edge
      poly(ctx, [[9, -32], [14, -20], [9, -12], [14, 0], [9, 10], [0, 54], [4, 20], [4, -32]], '#ff4757');
      line(ctx, 1, -30, 1, 48, '#ffffff', 1.8);
      // Heavy spiked gold crossguard & wrapped hilt
      poly(ctx, [[-24, -42], [24, -42], [18, -32], [-18, -32]], '#d9a441', INK_SOFT, 2.0);
      poly(ctx, [[-4.8, -64], [4.8, -64], [4.8, -42], [-4.8, -42]], '#4a1d1f', INK_SOFT, 2.0);
      diamond(ctx, 0, -67, 6, 6, '#ffd166', INK_SOFT, 1.6);
      ctx.restore();

      // Sharp flying crimson crystal shards
      poly(ctx, [[-48, -28], [-34, -22], [-42, -12]], '#ff5c7a');
      poly(ctx, [[48, 22], [58, 12], [54, 30]], '#e11d48');
    },

    C(ctx) {
      // Authentic pickupsRenderer.lua faceted 8-point heart sheared into 2 offset halves
      ctx.save(); ctx.translate(-12, 14);
      fillPoly(ctx, [[0, 0], [-40, -19], [-20, -36], [0, -19]], '#ff5c7a');
      fillPoly(ctx, [[0, 0], [0, 40], [-35, 6], [-40, -19]], '#e02447');
      strokePoly(ctx, [[0, -19], [-20, -36], [-40, -19], [-35, 6], [0, 40], [0, 0]], INK_GEO, 2.4);
      fillPoly(ctx, [[-18, -26], [-11, -21], [-15, -14], [-22, -19]], '#ffffff');
      ctx.restore();

      ctx.save(); ctx.translate(14, 4);
      fillPoly(ctx, [[0, 0], [0, -19], [20, -36], [40, -19]], '#e02447');
      fillPoly(ctx, [[0, 0], [40, -19], [35, 6], [0, 40]], '#8f1128');
      strokePoly(ctx, [[0, -19], [20, -36], [40, -19], [35, 6], [0, 40], [0, 0]], INK_GEO, 2.4);
      ctx.restore();

      // Angular crimson-gold battle-blade shearing cleanly between halves
      ctx.save(); ctx.rotate(0.46);
      poly(ctx, [[-9, -30], [9, -30], [8, 24], [0, 56], [-8, 24]], '#ffd166', INK_GEO, 2.2);
      fillPoly(ctx, [[-7, -28], [0, -28], [0, 50], [-6, 22]], '#fff3b0');
      poly(ctx, [[-20, -38], [20, -38], [14, -29], [-14, -29]], '#e74c3c', INK_GEO, 2.0);
      poly(ctx, [[-4.5, -58], [4.5, -58], [4.5, -38], [-4.5, -38]], '#334155', INK_GEO, 2.0);
      ctx.restore();

      squareGlint(ctx, -38, -26, 5.5, '#ff5c7a');
      squareGlint(ctx, 46, 30, 5, '#ffd166');
    },
  },

  // ----------------------------------------------------------
  // 24. destiny_titan — Coração de Titã
  // ----------------------------------------------------------
  destiny_titan: {
    A(ctx) {
      const emer = '#34d399';
      const sil = '#e2e8f0';
      // Monumental emerald-vitality heart silhouette (upper center)
      ctx.save(); ctx.translate(0, -18);
      ctx.beginPath();
      ctx.moveTo(0, 38);
      ctx.bezierCurveTo(-48, 12, -48, -36, -18, -36);
      ctx.bezierCurveTo(-6, -36, 0, -22, 0, -16);
      ctx.bezierCurveTo(0, -22, 6, -36, 18, -36);
      ctx.bezierCurveTo(48, -36, 48, 12, 0, 38);
      ctx.closePath();
      ctx.fillStyle = rgba(emer, 0.25); ctx.fill();
      ctx.strokeStyle = emer; ctx.lineWidth = 3.0; ctx.stroke();
      ctx.restore();

      // Crossed silver-bone chains binding heart tightly
      line(ctx, -34, -34, 34, 0, sil, 4.2);
      line(ctx, 34, -34, -34, 0, sil, 4.2);
      diamond(ctx, 0, -17, 7, 7, VOID, sil, 2.2);
      // Vertical chain dropping to anchor
      line(ctx, 0, 14, 0, 46, sil, 4.2);
      // Bold gothic anchor below
      arcStroke(ctx, 0, 42, 24, 0.25, Math.PI - 0.25, IVORY, 4.4);
      line(ctx, -16, 34, 16, 34, IVORY, 3.6);
      poly(ctx, [[-26, 42], [-20, 34], [-14, 48]], IVORY);
      poly(ctx, [[26, 42], [20, 34], [14, 48]], IVORY);
    },

    B(ctx) {
      // Massive stone-and-emerald Titan heart
      ctx.save(); ctx.translate(0, -18);
      ctx.beginPath();
      ctx.moveTo(0, 40);
      ctx.bezierCurveTo(-50, 12, -50, -38, -20, -38);
      ctx.bezierCurveTo(-6, -38, 0, -22, 0, -16);
      ctx.bezierCurveTo(0, -22, 6, -38, 20, -38);
      ctx.bezierCurveTo(50, -38, 50, 12, 0, 40);
      ctx.closePath();
      ctx.fillStyle = '#047857'; ctx.fill();
      ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 2.4; ctx.stroke();
      // Hard-edge emerald lit facet + dark stone side
      fillPoly(ctx, [[-34, -14], [-20, -34], [-4, -18], [-12, 12]], '#34d399');
      fillPoly(ctx, [[0, 36], [2, -16], [36, -8], [28, 16]], '#064e3b');
      ctx.restore();

      // Forged iron cross-shackle bands
      line(ctx, -34, -34, 34, -2, INK_SOFT, 9.5);
      line(ctx, -34, -34, 34, -2, '#cbd5e1', 5.0);
      line(ctx, 34, -34, -34, -2, INK_SOFT, 9.5);
      line(ctx, 34, -34, -34, -2, '#94a3b8', 5.0);

      // Heavy forged chain links dropping straight into prison iron ball
      for (const cy of [12, 24]) {
        ctx.strokeStyle = '#cbd5e1'; ctx.lineWidth = 3.4;
        ctx.beginPath(); ctx.ellipse(0, cy, 5, 7.5, 0, 0, TAU); ctx.stroke();
      }
      // Heavy iron prison weight ball at bottom
      ctx.fillStyle = '#334155';
      ctx.beginPath(); ctx.arc(0, 48, 22, 0, TAU); ctx.fill();
      ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 2.4; ctx.stroke();
      // Crisp cel-shaded iron highlight crescent
      ctx.fillStyle = '#94a3b8';
      ctx.beginPath(); ctx.arc(-7, 41, 7.5, 0, TAU); ctx.fill();
      // Downward gravity chevrons on flanks
      poly(ctx, [[-44, 30], [-36, 30], [-40, 42]], '#f87171');
      poly(ctx, [[36, 30], [44, 30], [40, 42]], '#f87171');
    },

    C(ctx) {
      // Faceted emerald crystal heart (pickupsRenderer.lua geometry)
      drawFacetedHeartWhole(ctx, 0, -20, 0.96, '#7bed9f', '#b8ffd0', '#2ecc71', '#1b8a4e');
      // Thick angular steel iron-bands clamped across heart
      poly(ctx, [[-38, -28], [38, -12], [36, -4], [-40, -20]], '#64748b', INK_GEO, 2.0);
      fillPoly(ctx, [[-36, -26.5], [36, -11], [36, -8], [-38, -23.5]], '#cbd5e1');
      poly(ctx, [[-38, -12], [38, -28], [40, -20], [-36, -4]], '#475569', INK_GEO, 2.0);
      squareGlint(ctx, 0, -18, 6.5, '#ffd166');
      // Chain link vertical bar
      poly(ctx, [[-4.5, 10], [4.5, 10], [4.5, 34], [-4.5, 34]], '#94a3b8', INK_GEO, 2.0);
      // Heavy chamfered steel anchor block at bottom
      poly(ctx, [[-26, 32], [26, 32], [34, 42], [30, 60], [-30, 60], [-34, 42]], '#57606f', INK_GEO, 2.4);
      fillPoly(ctx, [[-24, 34], [24, 34], [30, 42], [-30, 42]], '#8f9fb2');
      poly(ctx, [[-12, 46], [12, 46], [0, 56]], '#ff5c7a');
    },
  },

  // ----------------------------------------------------------
  // 25. destiny_arcane_frenzy — Tormenta Arcana (NO hourglass!)
  // ----------------------------------------------------------
  destiny_arcane_frenzy: {
    A(ctx) {
      const mag = '#e879f9';
      // Fractured geometric arcane ritual wheel (2 separated arcs)
      arcStroke(ctx, -4, 0, 52, Math.PI * 0.65, Math.PI * 1.48, '#c084fc', 3.4);
      arcStroke(ctx, 4, 0, 52, -Math.PI * 0.35, Math.PI * 0.48, '#c084fc', 3.4);
      arcStroke(ctx, 0, 0, 36, 0.3, Math.PI - 0.3, rgba(IVORY, 0.45), 1.8);
      arcStroke(ctx, 0, 0, 36, Math.PI + 0.3, TAU - 0.3, rgba(IVORY, 0.45), 1.8);
      // Crimson fracture warning ticks
      line(ctx, -42, -48, -22, -26, '#ff4757', 2.8);
      line(ctx, 22, 26, 42, 48, '#ff4757', 2.8);
      // Razor jagged magenta-white lightning bolt tearing center
      poly(ctx, [[12, -62], [-20, 4], [2, 4], [-14, 62], [24, -6], [2, -6]], mag);
      poly(ctx, [[8, -46], [-12, 2], [4, 2], [-8, 46], [14, -4], [0, -4]], IVORY);
    },

    B(ctx) {
      // Shattering dark-obsidian arcane ring/buckler overloading outward
      poly(ctx, [[-48, -24], [-22, -52], [-8, -20], [-30, 8]], '#2e1065', '#c084fc', 2.2);
      poly(ctx, [[14, -50], [48, -26], [32, 6], [6, -18]], '#3b0764', '#e879f9', 2.2);
      poly(ctx, [[-46, 22], [-18, 52], [-6, 20], [-28, 10]], '#1e1b4b', '#a855f7', 2.2);
      poly(ctx, [[12, 22], [46, 24], [24, 52], [4, 34]], '#2e1065', '#c084fc', 2.2);

      // Volatile magenta-violet & crimson storm forks exploding from broken core
      poly(ctx, [[10, -64], [-22, 6], [4, 6], [-18, 66], [28, -8], [2, -8]], '#e879f9', INK_SOFT, 2.0);
      poly(ctx, [[6, -48], [-12, 4], [4, 4], [-10, 48], [16, -6], [0, -6]], '#ffffff');
      // Crimson secondary forks
      poly(ctx, [[0, 0], [-56, -18], [-28, 4], [-58, 10]], '#ff4757');
      poly(ctx, [[0, 0], [56, -14], [28, 4], [60, 14]], '#ff4757');
    },

    C(ctx) {
      // Sharp angular faceted amethyst gear-wheel
      const g = gearPts(8, 54, 38);
      poly(ctx, g, '#7e22ce', INK_GEO, 2.2);
      fillPoly(ctx, [[-48, -24], [0, -52], [44, -22], [0, 8]], '#c084fc');
      // Dark center cavity
      ctx.fillStyle = '#140826';
      ctx.beginPath(); ctx.arc(0, 0, 22, 0, TAU); ctx.fill();
      ctx.strokeStyle = INK_GEO; ctx.lineWidth = 2.2; ctx.stroke();
      // Stark crimson warning cracks diagonally
      line(ctx, -32, -40, -10, -10, '#ff4757', 4.4);
      line(ctx, 10, 10, 32, 40, '#ff4757', 4.4);
      // Stepped white-violet lightning bolt surging through hub
      poly(ctx, [[12, -52], [-18, 4], [4, 4], [-12, 52], [22, -6], [2, -6]], '#e879f9', INK_GEO, 2.0);
      fillPoly(ctx, [[8, -38], [-10, 2], [4, 2], [-6, 38], [14, -4], [0, -4]], '#ffffff');
      squareGlint(ctx, -46, -18, 5, '#ff4757');
      squareGlint(ctx, 48, 18, 5, '#ff4757');
    },
  },

  // ----------------------------------------------------------
  // 26. destiny_midas — Cobiça Maldita de Midas
  // ----------------------------------------------------------
  destiny_midas: {
    A(ctx) {
      const gold = '#ffd166';
      const crim = '#ff4757';
      // Gothic fractured golden crown at top
      poly(ctx, [[-42, -10], [-46, -50], [-20, -28], [-4, -56], [-4, -10]], gold);
      poly(ctx, [[4, -10], [4, -56], [20, -28], [46, -50], [42, -10]], '#d49a1d');
      line(ctx, 0, -56, 0, -8, crim, 3.0);
      // Weeping crimson blood drop falling straight onto coin
      poly(ctx, [[0, -6], [7, 10], [0, 18], [-7, 10]], crim, IVORY, 1.3);
      // Embossed golden sovereign coin below
      ctx.strokeStyle = gold; ctx.lineWidth = 3.0;
      ctx.beginPath(); ctx.arc(0, 42, 24, 0, TAU); ctx.stroke();
      ctx.strokeStyle = rgba(IVORY, 0.55); ctx.lineWidth = 1.6;
      ctx.beginPath(); ctx.arc(0, 42, 16, 0, TAU); ctx.stroke();
      diamond(ctx, 0, 42, 6.5, 9, IVORY);
    },

    B(ctx) {
      // Cracked bleeding gold sovereign coin at base
      ctx.fillStyle = '#92400e';
      ctx.beginPath(); ctx.arc(2.5, 42, 28, 0, TAU); ctx.fill();
      ctx.fillStyle = '#f1b832';
      ctx.beginPath(); ctx.arc(0, 38, 28, 0, TAU); ctx.fill();
      ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 2.4; ctx.stroke();
      ctx.strokeStyle = '#92400e'; ctx.lineWidth = 2.0;
      ctx.beginPath(); ctx.arc(0, 38, 20, 0, TAU); ctx.stroke();
      diamond(ctx, 0, 38, 7.5, 11, '#fff3b0', '#92400e', 1.6);
      // Crimson bleeding crack across coin
      line(ctx, 8, 12, -4, 38, '#dc2626', 4.2);
      line(ctx, -4, 38, -10, 64, '#dc2626', 3.8);

      // Heavy cursed gilded Midas crown with sharp crimson thorns above
      poly(ctx, [[-46, 2], [-52, -46], [-22, -20], [0, -56], [22, -20], [52, -46], [46, 2]], '#b45309', INK_SOFT, 2.4);
      fillPoly(ctx, [[-44, 0], [-49, -43], [-21, -18], [0, -52], [0, 0]], '#f1c40f');
      // Sharp crimson curse thorns embedded in crown band
      diamond(ctx, -24, -14, 5.5, 8, '#ff4757', INK_SOFT, 1.4);
      diamond(ctx, 24, -14, 5.5, 8, '#ff4757', INK_SOFT, 1.4);
      // Deep bleeding fissure down crown center + dripping blood drop
      line(ctx, 0, -52, -4, -24, '#ff4757', 3.8);
      line(ctx, -4, -24, 3, 2, '#ff4757', 3.8);
      poly(ctx, [[3, 2], [11, 18], [3, 28], [-5, 18]], '#ef4444', INK_SOFT, 1.6);
    },

    C(ctx) {
      // Authentic 3D extruded Hord Slayer gold coin (pickupsRenderer.lua:280-375)
      ctx.fillStyle = '#8c5204';
      ctx.beginPath(); ctx.ellipse(4, 36, 30, 30, 0, 0, TAU); ctx.fill();
      ctx.fillStyle = '#b86f04';
      ctx.beginPath(); ctx.ellipse(0, 36, 30, 30, 0, 0, TAU); ctx.fill();
      ctx.strokeStyle = INK_GEO; ctx.lineWidth = 2.4; ctx.stroke();
      ctx.fillStyle = '#f5c518';
      ctx.beginPath(); ctx.ellipse(0, 36, 24, 24, 0, 0, TAU); ctx.fill();
      fillPoly(ctx, [[0, 12], [-22, 24], [-10, 50], [10, 18]], '#fff099');
      diamond(ctx, 0, 36, 9, 13, '#fff4b8', '#a66304', 1.8);
      // Sharp crimson curse-crack bisecting coin
      line(ctx, 10, 10, -4, 36, '#ff3838', 4.4);
      line(ctx, -4, 36, -12, 62, '#ff3838', 4.0);

      // Angular faceted golden crown perched boldly above coin
      poly(ctx, [[-44, -2], [-48, -44], [-22, -22], [0, -52], [22, -22], [48, -44], [44, -2]], '#f1c40f', INK_GEO, 2.4);
      fillPoly(ctx, [[-42, -4], [-45, -40], [-21, -20], [0, -48], [0, -4]], '#fff3b0');
      fillPoly(ctx, [[0, -48], [21, -20], [45, -40], [42, -4], [0, -4]], '#d49a1d');
      diamond(ctx, 0, -20, 6.5, 9, '#ff4757', INK_GEO, 1.8);
      squareGlint(ctx, -38, -34, 4.5, '#ffffff');
    },
  },

  // ----------------------------------------------------------
  // 27. destiny_executioner — Olho do Algoz
  // ----------------------------------------------------------
  destiny_executioner: {
    A(ctx) {
      const crim = '#ff4757';
      // Crosshair cardinal ticks
      line(ctx, 0, -64, 0, -40, IVORY, 2.2);
      line(ctx, 0, 40, 0, 64, IVORY, 2.2);
      line(ctx, -72, 0, -58, 0, crim, 2.2);
      line(ctx, 58, 0, 72, 0, crim, 2.2);
      // Slender gothic almond eye outline
      ctx.beginPath();
      ctx.moveTo(-62, 0);
      ctx.quadraticCurveTo(0, -46, 62, 0);
      ctx.quadraticCurveTo(0, 46, -62, 0);
      ctx.closePath();
      ctx.fillStyle = VOID; ctx.fill();
      ctx.strokeStyle = IVORY; ctx.lineWidth = 2.8; ctx.stroke();
      // Iris ring
      ctx.strokeStyle = crim; ctx.lineWidth = 2.6;
      ctx.beginPath(); ctx.arc(0, 0, 22, 0, TAU); ctx.stroke();
      // Razor vertical dagger-slit pupil
      poly(ctx, [[0, -34], [7.5, 0], [0, 34], [-7.5, 0]], '#ffd166');
      poly(ctx, [[0, -22], [3.2, 0], [0, 22], [-3.2, 0]], VOID);
    },

    B(ctx) {
      // Menacing predator crimson eye (editorial cel-shading)
      const eyePath = () => {
        ctx.beginPath();
        ctx.moveTo(-64, 0);
        ctx.quadraticCurveTo(0, -48, 64, 0);
        ctx.quadraticCurveTo(0, 48, -64, 0);
        ctx.closePath();
      };
      eyePath();
      ctx.fillStyle = '#ffe4e6'; ctx.fill();
      ctx.save();
      eyePath(); ctx.clip();
      fillPoly(ctx, [[-68, 0], [68, -28], [68, 48], [-68, 48]], '#dc2626');
      fillPoly(ctx, [[-68, 12], [68, -6], [68, 48], [-68, 48]], '#7f1d1d');
      ctx.restore();
      // Re-build almond contour before stroking (Canvas restore does not restore current path!)
      eyePath();
      ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 2.6; ctx.stroke();
      ctx.strokeStyle = '#ff7675'; ctx.lineWidth = 1.4; ctx.stroke();

      // Deep dark ruby iris disc
      ctx.fillStyle = '#180514';
      ctx.beginPath(); ctx.arc(0, 0, 25, 0, TAU); ctx.fill();
      ctx.strokeStyle = '#ff6b6b'; ctx.lineWidth = 2.6; ctx.stroke();
      // Blazing gold-red vertical blade-slit pupil
      poly(ctx, [[0, -34], [8.5, 0], [0, 34], [-8.5, 0]], '#ffd166', INK_SOFT, 1.8);
      poly(ctx, [[0, -24], [3.8, 0], [0, 24], [-3.8, 0]], '#ff1744');
      diamond(ctx, -14, -10, 5.5, 5.5, '#ffffff');

      // Fierce diagonal scar-cut slashing across lid
      line(ctx, -40, -48, 28, 48, INK_SOFT, 6.5);
      line(ctx, -40, -48, 28, 48, '#ff4757', 2.8);
    },

    C(ctx) {
      // Flanked by 2 sharp crimson targeting chevrons
      poly(ctx, [[-72, -16], [-62, -16], [-52, 0], [-62, 16], [-72, 16], [-62, 0]], '#ff4757', INK_GEO, 1.6);
      poly(ctx, [[72, -16], [62, -16], [52, 0], [62, 16], [72, 16], [62, 0]], '#ff4757', INK_GEO, 1.6);

      // Angular faceted diamond-almond abyssal eye
      const eye = [[-54, 0], [-24, -32], [24, -32], [54, 0], [24, 32], [-24, 32]];
      poly(ctx, eye, '#991b1b', INK_GEO, 2.4);
      fillPoly(ctx, [[-50, 0], [-22, -29], [22, -29], [0, 0]], '#ef4444');
      fillPoly(ctx, [[-22, -29], [0, -29], [0, 0], [-36, -6]], '#ff7675');
      // Obsidian octagonal iris
      poly(ctx, [[-22, -10], [-10, -22], [10, -22], [22, -10], [22, 10], [10, 22], [-10, 22], [-22, 10]], '#12081c', '#fca5a5', 2.0);
      // Blazing golden-white vertical blade-slit pupil
      poly(ctx, [[0, -32], [8.5, 0], [0, 32], [-8.5, 0]], '#ffd166', INK_GEO, 1.8);
      poly(ctx, [[0, -22], [3.5, 0], [0, 22], [-3.5, 0]], '#ffffff');
      squareGlint(ctx, -14, -10, 5, '#ffffff');
    },
  },

  // ----------------------------------------------------------
  // 28. destiny_spectral — Dança Espectral
  // ----------------------------------------------------------
  destiny_spectral: {
    A(ctx) {
      const cyan = '#38bdf8';
      // Ethereal cyan-ivory phantom wing-arc sweeping above
      ctx.save(); ctx.translate(6, -14);
      poly(ctx, [[-34, 16], [-12, -32], [44, -38], [26, -16], [42, -10], [20, 8], [-12, 22]], rgba(cyan, 0.34), IVORY, 2.2);
      line(ctx, -18, 12, 28, -24, cyan, 2.0);
      ctx.restore();
      // Split hollow crimson-emerald vitality drop below (cost: -60% healing)
      ctx.save(); ctx.translate(0, 34);
      poly(ctx, [[-4, -22], [-22, 8], [-10, 24], [-4, 24], [-8, 4]], VOID, '#ff5c7a', 2.4);
      poly(ctx, [[5, -20], [22, 8], [10, 24], [4, 24], [2, 6]], VOID, '#34d399', 2.4);
      ctx.restore();
    },

    B(ctx) {
      // Ghostly tattered violet-cyan spectral wing (Kael phase colors)
      ctx.save(); ctx.translate(6, -18);
      const plumes = [
        [[-30, 20], [-4, -38], [52, -38], [32, -16], [-12, 26]],
        [[-26, 22], [12, -16], [56, -12], [32, 4], [-10, 28]],
        [[-22, 24], [14, 4], [44, 14], [20, 26], [-8, 30]],
      ];
      const cols = ['#6d28d9', '#38bdf8', '#e0faff'];
      for (let i = 0; i < plumes.length; i++) {
        poly(ctx, plumes[i], cols[i], INK_SOFT, 1.9);
      }
      // Subtle cyan-violet speed streak
      line(ctx, -64, 4, -24, -8, '#c084fc', 2.4);
      line(ctx, -56, 20, -22, 12, '#38bdf8', 2.0);
      ctx.restore();

      // Shattered cracked emerald healing droplet spilling shards below
      ctx.save(); ctx.translate(-4, 34);
      poly(ctx, [[-4, -24], [-22, 6], [-12, 24], [-4, 24], [-8, 2]], '#10b981', INK_SOFT, 2.0);
      poly(ctx, [[6, -18], [24, 10], [14, 24], [5, 24], [2, 6]], '#dc2626', INK_SOFT, 2.0);
      // Dry shards flying apart
      poly(ctx, [[-34, 8], [-24, 14], [-30, 22]], '#34d399');
      poly(ctx, [[32, 4], [42, 10], [34, 20]], '#ff5c7a');
      ctx.restore();
    },

    C(ctx) {
      // Angular stepped spectral-cyan & amethyst wing
      ctx.save(); ctx.translate(6, -18);
      const blades = [
        [[-28, 16], [0, -38], [52, -38], [30, -18], [-10, 22]],
        [[-24, 20], [14, -18], [52, -14], [30, 2], [-8, 24]],
        [[-20, 24], [12, 2], [40, 12], [22, 24], [-6, 28]],
      ];
      const bCols = ['#7c3aed', '#38bdf8', '#e0faff'];
      for (let i = 0; i < blades.length; i++) {
        poly(ctx, blades[i], bCols[i], INK_GEO, 2.1);
      }
      squareGlint(ctx, -50, -6, 5.5, '#c084fc');
      squareGlint(ctx, -58, 12, 4.5, '#38bdf8');
      ctx.restore();

      // Sheared & drained emerald-crimson faceted healing droplet split in two
      ctx.save(); ctx.translate(-2, 34);
      poly(ctx, [[-4, -22], [-22, 8], [-10, 24], [-4, 24]], '#2ecc71', INK_GEO, 2.0);
      fillPoly(ctx, [[-6, -16], [-18, 6], [-10, 18], [-6, 18]], '#7bed9f');
      poly(ctx, [[6, -18], [24, 10], [12, 24], [6, 24]], '#e74c3c', INK_GEO, 2.0);
      fillPoly(ctx, [[8, -12], [20, 10], [12, 18], [8, 18]], '#ff7675');
      // Crisp diagonal cut line
      line(ctx, -18, 18, 22, -12, '#ffffff', 2.2);
      ctx.restore();
    },
  },

  // ----------------------------------------------------------
  // 29. destiny_temporal_rift — Pacto da Fenda Temporal (NO hourglass!)
  // ----------------------------------------------------------
  destiny_temporal_rift: {
    A(ctx) {
      // Snapped slender upright steel sword cleanly offset by diagonal rift
      ctx.save(); ctx.translate(-8, 18); ctx.rotate(-0.62);
      poly(ctx, [[-6, -14], [6, -14], [6, 28], [-6, 28]], '#cbd5e1');
      poly(ctx, [[-22, 26], [22, 26], [14, 34], [-14, 34]], '#ffd166');
      line(ctx, 0, 34, 0, 56, '#e2e8f0', 4.0);
      ctx.restore();
      ctx.save(); ctx.translate(18, -18); ctx.rotate(-0.62);
      poly(ctx, [[0, -40], [6.5, -14], [6, 18], [-6, 18], [-6.5, -14]], '#f8fafc');
      ctx.restore();
      // Blazing diagonal dimensional rift tear
      poly(ctx, [[-58, -50], [-8, -14], [-20, 0], [18, 12], [58, 50], [8, 18], [20, 2], [-18, -12]], '#c084fc');
      line(ctx, -50, -43, 50, 43, '#00f5d4', 2.6);
      // 2 crisp golden clock-hand ticks
      diamond(ctx, -38, -2, 5, 11, '#ffd166');
      diamond(ctx, 38, 8, 5, 11, '#ffd166');
    },

    B(ctx) {
      // Dramatic editorial composition: horizontal broken blade cleaved by sweeping curved spacetime breach
      // Back curved golden clock-dial arc fragments
      arcStroke(ctx, 0, 0, 58, -0.75, 0.45, '#ffd166', 2.4);
      arcStroke(ctx, 0, 0, 58, Math.PI - 0.65, Math.PI + 0.55, '#ffd166', 2.4);

      // Left broken hilt & half-blade drifting left-down
      ctx.save(); ctx.translate(-28, 10); ctx.rotate(-0.18);
      poly(ctx, [[-34, -4.5], [-12, -4.5], [-12, 4.5], [-34, 4.5]], '#1e293b', INK_SOFT, 2.0);
      poly(ctx, [[-14, -18], [-6, -18], [-6, 18], [-14, 18]], '#d9a441', INK_SOFT, 2.0);
      poly(ctx, [[-6, -10], [26, -10], [18, 10], [-6, 10]], '#64748b', INK_SOFT, 2.2);
      fillPoly(ctx, [[-4, -8], [22, -8], [20, 0], [-4, 0]], '#f1f5f9');
      ctx.restore();

      // Right broken sword tip drifting right-up
      ctx.save(); ctx.translate(30, -8); ctx.rotate(-0.18);
      poly(ctx, [[-16, -10], [14, -10], [38, 0], [14, 10], [-22, 10]], '#64748b', INK_SOFT, 2.2);
      fillPoly(ctx, [[-14, -8], [13, -8], [34, 0], [-18, 0]], '#ffffff');
      ctx.restore();

      // Vertical-leaning jagged violet-cyan spacetime breach ripping through the sword
      poly(ctx, [
        [-8, -68], [18, -28], [2, -16], [14, 8], [-4, 24], [8, 68],
        [-16, 26], [-2, 12], [-18, -12], [0, -28],
      ], '#a855f7', INK_SOFT, 2.2);
      poly(ctx, [[-5, -54], [10, -26], [-2, -12], [8, 10], [-4, 24], [4, 52], [-10, 22], [2, 8], [-10, -12]], '#38bdf8');
      line(ctx, -4, -46, 2, 46, '#ffffff', 2.4);
      // Floating shattered steel chips
      poly(ctx, [[-4, -40], [10, -48], [6, -34]], '#cbd5e1');
      poly(ctx, [[12, 34], [24, 42], [10, 46]], '#ffd166');
    },

    C(ctx) {
      // Angular faceted steel sword sheared into 2 cleanly offset halves
      ctx.save(); ctx.translate(-22, 24); ctx.rotate(-0.62);
      poly(ctx, [[-11, -16], [11, -16], [10, 20], [-10, 20]], '#57606f', INK_GEO, 2.2);
      fillPoly(ctx, [[-9, -14], [0, -14], [0, 18], [-8, 18]], '#e2e8f0');
      poly(ctx, [[-23, 18], [23, 18], [16, 28], [-16, 28]], '#f1c40f', INK_GEO, 2.0);
      poly(ctx, [[-4.5, 28], [4.5, 28], [4.5, 48], [-4.5, 48]], '#1e293b', INK_GEO, 2.0);
      ctx.restore();

      ctx.save(); ctx.translate(22, -22); ctx.rotate(-0.62);
      poly(ctx, [[0, -38], [12, -10], [11, 16], [-11, 16], [-12, -10]], '#57606f', INK_GEO, 2.2);
      fillPoly(ctx, [[0, -35], [0, 14], [-9, -8]], '#ffffff');
      ctx.restore();

      // Stepped violet-cyan dimensional rift bolt tearing clean between halves
      poly(ctx, [
        [-58, -52], [-10, -14], [-22, -2], [20, 12], [58, 52],
        [8, 20], [22, 4], [-20, -10],
      ], '#a855f7', INK_GEO, 2.2);
      fillPoly(ctx, [[-46, -42], [-6, -10], [16, 14], [46, 42], [4, 12], [-14, -8]], '#38bdf8');
      line(ctx, -44, -40, 44, 40, '#ffffff', 2.4);

      // Crisp golden diamond time-ticks
      diamond(ctx, -38, 2, 5.5, 11, '#ffd166', INK_GEO, 1.6);
      diamond(ctx, 38, 6, 5.5, 11, '#ffd166', INK_GEO, 1.6);
    },
  },
};
