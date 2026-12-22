// Hord Slayer — Card Icons Review: Batch 3 Targeted Revision (#28 destiny_spectral)
// Unmistakably combines spectral speed (winged boot / phantom wing / dash) WITH a cracked/shattered emerald healing potion bottle (+ cork + white +).
// Safe frame: centered at (0,0) in 192x192 cell, all art strictly within [-78, +78].

export const BATCH3_REV_META = [
  {
    index: 28,
    id: 'destiny_spectral',
    title: 'Dança Espectral',
    badge: 'Pacto Proibido',
    rarity: 'card-cursed',
    desc: '+35% velocidade mov.  •  −60% cura de itens e poções',
    captionV1: 'Bota alada espectral avançando e estilhaçando poção de cura (+)',
    captionV2: 'Poção de cura em foco fatiada por corte espectral e asa fantasma',
    captionV3: 'Frasco #22 C rachado em carmesim sob asa angular espectral',
  },
];

const TAU = Math.PI * 2;
const INK_SOFT = '#0f1421';
const INK_GEO = '#0d121f';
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

function strokePoly(ctx, pts, stroke, lw = 2) {
  polyPath(ctx, pts);
  ctx.strokeStyle = stroke;
  ctx.lineWidth = lw;
  ctx.stroke();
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

function octagonPts(x, y, rx, ry, rot = Math.PI / 8) {
  const pts = [];
  for (let i = 0; i < 8; i++) {
    const a = rot + i * (TAU / 8);
    pts.push([x + Math.cos(a) * rx, y + Math.sin(a) * ry]);
  }
  return pts;
}

function drawPlusCross(ctx, cx, cy, arm, thick, fill, stroke = null, lw = 1.4) {
  const t = thick * 0.5;
  const pts = [
    [cx - t, cy - arm], [cx + t, cy - arm],
    [cx + t, cy - t], [cx + arm, cy - t],
    [cx + arm, cy + t], [cx + t, cy + t],
    [cx + t, cy + arm], [cx - t, cy + arm],
    [cx - t, cy + t], [cx - arm, cy + t],
    [cx - arm, cy - t], [cx - t, cy - t],
  ];
  poly(ctx, pts, fill, stroke, lw);
}

// Spectral winged boot echoing user's approved #16 V2 silhouette
function drawSpectralBoot(ctx, x, y, sc = 1, rot = -0.22) {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(rot);
  ctx.scale(sc, sc);

  // Ghostly wind-shear streak under sole
  ctx.beginPath();
  ctx.moveTo(-64, 48);
  ctx.quadraticCurveTo(-8, 58, 52, 42);
  ctx.quadraticCurveTo(-4, 46, -54, 38);
  ctx.closePath();
  ctx.fillStyle = '#38bdf8';
  ctx.fill();

  // Layered violet-cyan falcon plumes
  const plumes = [
    [[-8, 12], [-28, -42], [-72, -48], [-44, -22], [-10, 18]],
    [[-10, 16], [-34, -18], [-68, -14], [-40, 2], [-10, 22]],
    [[-10, 20], [-28, 4], [-54, 16], [-30, 24], [-8, 26]],
  ];
  const pCols = ['#6d28d9', '#38bdf8', '#e0faff'];
  for (let i = 0; i < plumes.length; i++) {
    poly(ctx, plumes[i], pCols[i], INK_SOFT, 2.0);
    const p = plumes[i];
    line(ctx, p[0][0] - 6, p[0][1] - 4, p[2][0] + 10, p[2][1] + 2, rgba('#ffffff', 0.72), 1.6);
  }

  // Spectral phantom armored boot body
  const body = [
    [-6, -42], [28, -42], [26, 10],
    [48, 22], [62, 32], [58, 44],
    [-14, 44], [-18, 36], [-12, 10], [-8, -32],
  ];
  poly(ctx, body, '#4c1d95', '#e0faff', 2.2);
  fillPoly(ctx, [[-4, -40], [10, -40], [8, 42], [-12, 42], [-10, 12]], '#7c3aed');
  // Cyan cuff & spectral toe cap
  poly(ctx, [[-10, -48], [32, -48], [30, -30], [-8, -30]], '#38bdf8', INK_SOFT, 2.0);
  fillPoly(ctx, [[-8, -46], [14, -46], [14, -33], [-6, -33]], '#bae6fd');
  poly(ctx, [[34, 16], [62, 32], [58, 44], [32, 44]], '#0284c7', '#e0faff', 1.8);
  // Ankle clasp
  diamond(ctx, -4, 14, 7.5, 7.5, '#e0faff', '#4c1d95', 1.6);
  ctx.restore();
}

export const DRAWERS_BATCH3_REV = {
  destiny_spectral: {
    // V1: Relíquia Editorial — Spectral winged boot dashing upper-left across/shattering an emerald healing potion bottle lower-right
    V1(ctx) {
      // Speed wind streaks sweeping behind boot
      line(ctx, -74, -40, -40, -40, '#c084fc', 2.4);
      line(ctx, -74, -18, -44, -18, '#38bdf8', 2.2);
      line(ctx, -64, 4, -34, 4, '#e0faff', 1.8);

      // Emerald healing potion bottle at lower-right (clearly legible cork, neck, emerald fill, white +)
      ctx.save();
      ctx.translate(30, 26);
      ctx.rotate(0.18);
      // Neck & collar & cork
      poly(ctx, [[-9, -38], [9, -38], [10, -18], [-10, -18]], '#1e293b', INK_SOFT, 2.0);
      poly(ctx, [[-13, -24], [13, -24], [15, -16], [-15, -16]], '#eab308', INK_SOFT, 1.8);
      poly(ctx, [[-8, -50], [8, -50], [7, -38], [-7, -38]], '#a16207', INK_SOFT, 1.8);

      // Round apothecary belly clipped with emerald healing potion
      ctx.beginPath(); ctx.arc(0, 10, 32, 0, TAU);
      ctx.fillStyle = '#0f2622'; ctx.fill();
      ctx.save();
      ctx.beginPath(); ctx.arc(0, 10, 30, 0, TAU); ctx.clip();
      fillPoly(ctx, [[-34, -4], [34, -4], [34, 46], [-34, 46]], '#10b981');
      fillPoly(ctx, [[0, -4], [34, -4], [34, 46], [0, 46]], '#047857');
      fillPoly(ctx, [[-32, -4], [32, -4], [32, 2], [-32, 2]], '#a7f3d0');
      // Subtle specular glass curve
      ctx.fillStyle = rgba('#ffffff', 0.35);
      ctx.beginPath(); ctx.ellipse(-14, 4, 5, 12, 0.42, 0, TAU); ctx.fill();
      ctx.restore();
      // Rebuild outer path before stroking!
      ctx.beginPath(); ctx.arc(0, 10, 32, 0, TAU);
      ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 2.4; ctx.stroke();

      // White healing cross (+)
      drawPlusCross(ctx, 0, 11, 13, 7, '#ecfdf5', INK_SOFT, 1.6);

      // Glowing crimson curse crack slashing across bottle & cross
      ctx.beginPath();
      ctx.moveTo(-24, -12); ctx.lineTo(-4, 4); ctx.lineTo(4, -2); ctx.lineTo(24, 24);
      ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 5.4; ctx.stroke();
      ctx.strokeStyle = '#ff385c'; ctx.lineWidth = 2.6; ctx.stroke();

      // Shattered glass & emerald-crimson liquid shards bursting off lower-right
      poly(ctx, [[32, 2], [44, -4], [38, 10]], '#a7f3d0', INK_SOFT, 1.5);
      poly(ctx, [[28, 30], [42, 34], [34, 44]], '#ff4757', INK_SOFT, 1.5);
      poly(ctx, [[-34, 26], [-24, 34], [-32, 42]], '#34d399', INK_SOFT, 1.5);
      ctx.restore();

      // Spectral winged boot dashing cleanly at upper-left (echoing #16 V2)
      drawSpectralBoot(ctx, -26, -28, 0.66, -0.24);
    },

    // V2: Foco na Poção — Prominent emerald healing potion bottle sheared diagonally by a spectral dash slash & phantom wing
    V2(ctx) {
      // Swept ghostly spectral wing arcing cleanly behind bottle
      ctx.save();
      ctx.translate(-14, -26);
      ctx.rotate(-0.14);
      const wing = [
        [[-10, 26], [-32, -32], [-66, -34], [-44, -12], [-12, 30]],
        [[-8, 30], [-24, -8], [-58, -4], [-34, 12], [-10, 34]],
      ];
      poly(ctx, wing[0], '#6d28d9', INK_SOFT, 2.0);
      poly(ctx, wing[1], '#38bdf8', '#e0faff', 1.8);
      ctx.restore();

      // Helper draws a full large round emerald healing potion centered at (0, 12)
      const drawPotionBody = (offsetX, offsetY, clipHalf) => {
        ctx.save();
        ctx.translate(offsetX, offsetY);
        ctx.rotate(0.06);
        // Diagonal shear half-plane clip
        ctx.beginPath();
        if (clipHalf === 'top') {
          ctx.moveTo(-100, 48); ctx.lineTo(100, -56); ctx.lineTo(100, -100); ctx.lineTo(-100, -100);
        } else {
          ctx.moveTo(-100, 48); ctx.lineTo(100, -56); ctx.lineTo(100, 100); ctx.lineTo(-100, 100);
        }
        ctx.closePath();
        ctx.clip();

        // Cork + collar + neck
        poly(ctx, [[-10, -56], [10, -56], [9, -40], [-9, -40]], '#a16207', INK_SOFT, 2.0);
        poly(ctx, [[-14, -42], [14, -42], [14, -34], [-14, -34]], '#dc2626', INK_SOFT, 1.8);
        poly(ctx, [[-12, -34], [12, -34], [12, -16], [-12, -16]], '#1e293b', INK_SOFT, 2.0);
        poly(ctx, [[-14, -22], [14, -22], [17, -14], [-17, -14]], '#eab308', INK_SOFT, 1.8);

        // Large unmistakable round bottle
        ctx.beginPath(); ctx.arc(0, 16, 40, 0, TAU);
        ctx.fillStyle = '#0f2622'; ctx.fill();
        ctx.save();
        ctx.beginPath(); ctx.arc(0, 16, 38, 0, TAU); ctx.clip();
        fillPoly(ctx, [[-42, -4], [42, -4], [42, 62], [-42, 62]], '#10b981');
        fillPoly(ctx, [[0, -4], [42, -4], [42, 62], [0, 62]], '#047857');
        fillPoly(ctx, [[-40, -4], [40, -4], [40, 2], [-40, 2]], '#a7f3d0');
        ctx.fillStyle = rgba('#ffffff', 0.42);
        ctx.beginPath(); ctx.ellipse(-18, 6, 6.5, 14, 0.42, 0, TAU); ctx.fill();
        ctx.restore();
        ctx.beginPath(); ctx.arc(0, 16, 40, 0, TAU);
        ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 2.6; ctx.stroke();

        // Bold white healing cross (+)
        drawPlusCross(ctx, 0, 17, 16, 8.5, '#ffffff', INK_SOFT, 1.9);
        ctx.restore();
      };

      // Bottom half shifted down-right, top half shifted up-left for dramatic clean slice!
      drawPotionBody(5, 6, 'bot');
      drawPotionBody(-5, -5, 'top');

      // Blazing violet-cyan spectral dash slash slicing cleanly along the fracture line
      ctx.beginPath();
      ctx.moveTo(-68, 44);
      ctx.quadraticCurveTo(0, -10, 72, -52);
      ctx.lineTo(52, -26);
      ctx.quadraticCurveTo(4, -2, -56, 38);
      ctx.closePath();
      ctx.fillStyle = '#38bdf8';
      ctx.fill();
      line(ctx, -64, 42, 68, -48, '#e0faff', 3.0);
      line(ctx, -56, 36, 46, -28, '#c084fc', 2.0);

      // Sharp speed arrowhead tip exiting top-right
      poly(ctx, [[72, -52], [50, -48], [58, -36], [56, -26]], '#e0faff', '#4c1d95', 1.7);

      // Crimson-emerald leak drops & broken glass shard below cut
      poly(ctx, [[40, 16], [54, 10], [46, 26]], '#ff4757', INK_SOFT, 1.6);
      poly(ctx, [[-42, 34], [-32, 46], [-44, 48]], '#34d399', INK_SOFT, 1.5);
      diamond(ctx, 30, 44, 5.5, 7, '#ff385c', INK_SOFT, 1.4);
    },

    // V3: Forja Geométrica — User's approved #22 C octagonal emerald healing flask fractured in crimson + stepped spectral wing above
    V3(ctx) {
      // Angular stepped spectral violet-cyan wing surging upper-right
      ctx.save();
      ctx.translate(26, -28);
      const blades = [
        [[-22, 18], [4, -40], [52, -40], [32, -20], [-8, 22]],
        [[-18, 22], [18, -20], [52, -16], [30, 2], [-4, 24]],
        [[-14, 26], [16, 0], [42, 10], [24, 22], [-2, 28]],
      ];
      const bCols = ['#7c3aed', '#38bdf8', '#e0faff'];
      for (let i = 0; i < blades.length; i++) {
        poly(ctx, blades[i], bCols[i], INK_GEO, 2.2);
      }
      ctx.restore();

      // Speed chevrons trailing upper-left
      poly(ctx, [[-64, -42], [-50, -42], [-40, -28], [-50, -14], [-64, -14], [-54, -28]], '#c084fc', INK_GEO, 1.6);
      poly(ctx, [[-44, -42], [-34, -42], [-24, -28], [-34, -14], [-44, -14], [-34, -28]], '#38bdf8', INK_GEO, 1.6);

      // Exact #22 C faceted octagonal emerald healing flask shifted lower-left
      ctx.save();
      ctx.translate(-16, 16);
      ctx.rotate(-0.10);
      const body = octagonPts(0, 12, 36, 36, Math.PI / 8);
      poly(ctx, body, '#102422', INK_GEO, 2.4);
      const inner = octagonPts(0, 12, 32.5, 32.5, Math.PI / 8);
      ctx.save();
      polyPath(ctx, inner); ctx.clip();
      fillPoly(ctx, [[-40, -4], [40, -4], [40, 56], [-40, 56]], '#2ecc71');
      fillPoly(ctx, [[0, -4], [40, -4], [40, 56], [0, 56]], '#1b8a4e');
      fillPoly(ctx, [[-38, -4], [38, -4], [38, 2], [-38, 2]], '#b8ffd0');
      ctx.restore();
      strokePoly(ctx, body, INK_GEO, 2.4);

      // Gold collar & cork
      poly(ctx, [[-12, -33], [12, -33], [15, -20], [-15, -20]], '#f1c40f', INK_GEO, 2.1);
      poly(ctx, [[-8, -46], [8, -46], [7, -33], [-7, -33]], '#a16207', INK_GEO, 2.0);
      // Crisp white + emblem
      drawPlusCross(ctx, 0, 13, 14, 7.5, '#ffffff', INK_GEO, 1.8);

      // Jagged crimson curse-fracture splitting the octagonal flask
      ctx.beginPath();
      ctx.moveTo(-26, -12); ctx.lineTo(-4, 6); ctx.lineTo(6, -2); ctx.lineTo(26, 30);
      ctx.strokeStyle = INK_GEO; ctx.lineWidth = 5.6; ctx.stroke();
      ctx.strokeStyle = '#ff385c'; ctx.lineWidth = 2.6; ctx.stroke();

      // Detached chipped crystal corner shard + crimson droplet
      poly(ctx, [[34, 8], [46, 0], [44, 16]], '#7bed9f', INK_GEO, 1.7);
      poly(ctx, [[30, 30], [42, 34], [36, 46]], '#ff4757', INK_GEO, 1.7);
      squareGlint(ctx, -18, -2, 5.5, '#ffffff');
      ctx.restore();

      squareGlint(ctx, 56, 26, 5.5, '#c084fc');
      squareGlint(ctx, 64, 42, 4.5, '#38bdf8');
    },
  },
};
