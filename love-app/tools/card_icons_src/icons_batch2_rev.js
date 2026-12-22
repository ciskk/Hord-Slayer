// Hord Slayer — Card Icons Review: Batch 2 Targeted Revision (#16 wings — Bota com Asa)
// Safe frame: centered at (0,0) in 192x192 cell, all art strictly within [-78, +78].

export const BATCH2_REV_META = [
  {
    index: 16,
    id: 'wings',
    title: 'Asas do Vento',
    badge: 'Passiva',
    rarity: 'card-common',
    desc: 'Aumenta sua velocidade de movimento.',
    captionV1: 'Greva alada clássica em aço/ouro com asa ciano-marfim',
    captionV2: 'Bota blindada de corrida com plumas de falcão e vento',
    captionV3: 'Greva angular chanfrada estilo Roland/Kael com asa cristal',
  },
];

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

export const DRAWERS_BATCH2_REV = {
  wings: {
    // V1: Selo do Tarô Arcano — Aristocratic dark-fantasy greave-boot facing right + sculpted cyan-ivory ankle wing
    V1(ctx) {
      const cyan = '#38bdf8';
      const gold = '#ffd166';
      // Fine slipstream wind lines behind heel
      line(ctx, -70, -6, -34, -10, rgba(cyan, 0.55), 2.0);
      line(ctx, -64, 14, -30, 14, rgba(IVORY, 0.65), 1.8);
      line(ctx, -56, 36, -24, 36, rgba(cyan, 0.45), 1.8);

      // Sculpted cyan-ivory wing unfurling boldly from ankle clasp
      ctx.beginPath();
      ctx.moveTo(-4, 10);
      ctx.quadraticCurveTo(-24, -44, -68, -50);
      ctx.lineTo(-50, -28);
      ctx.lineTo(-64, -22);
      ctx.lineTo(-42, -6);
      ctx.lineTo(-54, 4);
      ctx.quadraticCurveTo(-28, 12, -4, 18);
      ctx.closePath();
      ctx.fillStyle = cyan;
      ctx.fill();
      ctx.strokeStyle = IVORY;
      ctx.lineWidth = 2.0;
      ctx.stroke();
      // Negative-space feather vein cuts
      line(ctx, -10, 4, -50, -34, VOID, 2.0);
      line(ctx, -12, 10, -44, -10, VOID, 1.8);

      // Sleek aristocratic winged boot silhouette (facing right)
      const boot = [
        [-4, -46], [28, -46], [26, -36], [22, 14],
        [44, 24], [62, 34], [60, 48], [26, 48],
        [10, 46], [-10, 48], [-16, 42], [-12, 18], [-6, -34],
      ];
      poly(ctx, boot, '#263248', '#cbd5e1', 2.4);
      // Antique gold cuff trim & toe-cap filigree
      poly(ctx, [[-8, -50], [32, -50], [30, -36], [-6, -36]], VOID, gold, 2.4);
      poly(ctx, [[34, 20], [62, 34], [60, 48], [40, 48]], VOID, gold, 2.0);
      line(ctx, -14, 42, 60, 42, gold, 2.2);
      // Shin crease line
      line(ctx, 14, -30, 14, 22, rgba(IVORY, 0.55), 1.8);
      // Golden ankle wing clasp
      diamond(ctx, -4, 14, 7.5, 7.5, gold, IVORY, 1.6);
    },

    // V2: Relíquia Forjada — Dynamic armored traveler's boot tilted forward mid-stride + falcon-cyan plumes
    V2(ctx) {
      // Sharp sweeping wind-shear streak beneath sole
      ctx.beginPath();
      ctx.moveTo(-66, 52);
      ctx.quadraticCurveTo(-10, 62, 54, 46);
      ctx.quadraticCurveTo(-2, 50, -56, 42);
      ctx.closePath();
      ctx.fillStyle = '#38bdf8';
      ctx.fill();
      line(ctx, -56, 46, 26, 48, '#e0faff', 2.0);

      ctx.save();
      ctx.translate(4, 2);
      ctx.rotate(-0.22);

      // Layered hard-edge cel-shaded falcon-cyan plumes flaring upward-back from heel
      const plumes = [
        [[-8, 12], [-28, -42], [-72, -48], [-46, -24], [-10, 18]],
        [[-10, 16], [-34, -18], [-70, -16], [-42, 0], [-10, 22]],
        [[-10, 20], [-28, 2], [-56, 14], [-32, 24], [-8, 26]],
      ];
      const pCols = ['#0284c7', '#38bdf8', '#bae6fd'];
      for (let i = 0; i < plumes.length; i++) {
        poly(ctx, plumes[i], pCols[i], INK_SOFT, 2.0);
        const p = plumes[i];
        line(ctx, p[0][0] - 6, p[0][1] - 4, p[2][0] + 10, p[2][1] + 2, rgba('#ffffff', 0.72), 1.8);
      }

      // Rich worn leather armored boot body (facing right)
      const leather = [
        [-6, -42], [28, -42], [26, 10],
        [48, 22], [62, 32], [58, 44],
        [-14, 44], [-18, 36], [-12, 10], [-8, -32],
      ];
      poly(ctx, leather, '#523424', INK_SOFT, 2.4);
      fillPoly(ctx, [[-4, -40], [10, -40], [8, 42], [-12, 42], [-10, 12]], '#85583d');
      // Folded leather cuff
      poly(ctx, [[-10, -48], [32, -48], [30, -30], [-8, -30]], '#7c4a2e', INK_SOFT, 2.2);
      fillPoly(ctx, [[-8, -46], [14, -46], [14, -33], [-6, -33]], '#a36842');
      // Riveted steel shin-plate & toe armor
      poly(ctx, [[8, -28], [27, -28], [25, 14], [6, 12]], '#64748b', INK_SOFT, 2.0);
      fillPoly(ctx, [[10, -26], [25, -26], [23, 12], [18, 12]], '#94a3b8');
      poly(ctx, [[34, 15], [62, 32], [58, 44], [32, 44]], '#475569', INK_SOFT, 2.0);
      fillPoly(ctx, [[36, 18], [58, 32], [55, 36], [34, 34]], '#94a3b8');
      // Dark heavy sole & heel
      poly(ctx, [[-16, 38], [60, 38], [58, 46], [-14, 46]], '#1e293b', INK_SOFT, 2.0);
      // Brass ankle strap + wing buckle clasp
      poly(ctx, [[-14, 10], [28, 10], [28, 18], [-14, 18]], '#b45309', INK_SOFT, 1.8);
      poly(ctx, [[-12, 11], [16, 11], [16, 15], [-12, 15]], '#f1c40f');
      diamond(ctx, -6, 14, 6.5, 6.5, '#ffeaa7', INK_SOFT, 1.6);
      diamond(ctx, -6, 14, 2.8, 2.8, '#38bdf8');
      ctx.restore();
    },

    // V3: Forja Geométrica — Angular chamfered steel-and-gold greave-boot + stepped crystal-cyan wing
    V3(ctx) {
      // Pixel slipstream trail sparks behind
      squareGlint(ctx, -66, -12, 5.5, '#e0faff');
      squareGlint(ctx, -58, 12, 4.8, '#7dd3fc');
      squareGlint(ctx, -46, 34, 4.2, '#38bdf8');

      // Stepped polygonal crystal-cyan wing bolted to heel
      const blades = [
        [[-8, 6], [-28, -46], [-66, -50], [-46, -28], [-12, 12]],
        [[-10, 12], [-34, -22], [-66, -18], [-44, -2], [-12, 18]],
        [[-10, 18], [-28, 2], [-54, 12], [-34, 24], [-8, 24]],
      ];
      const bCols = ['#0284c7', '#38bdf8', '#bae6fd'];
      for (let i = 0; i < blades.length; i++) {
        poly(ctx, blades[i], bCols[i], INK_GEO, 2.1);
        const b = blades[i];
        fillPoly(ctx, [b[0], b[1], b[2], [(b[1][0] + b[3][0]) * 0.5, (b[1][1] + b[3][1]) * 0.5]], rgba('#ffffff', 0.35));
      }

      // Angular chamfered greave-boot (Roland / Kael geometric metal)
      const greave = [
        [-4, -46], [28, -46], [30, -34], [26, 12],
        [50, 22], [62, 32], [58, 46], [-14, 46], [-18, 36], [-10, 10], [-8, -34],
      ];
      poly(ctx, greave, '#57606f', INK_GEO, 2.4);
      // Lit front-left facet + deep shadow lower facet
      fillPoly(ctx, [[-2, -44], [14, -44], [14, 44], [-12, 44], [-8, 12], [-6, -34]], '#8f9fb2');
      fillPoly(ctx, [[-14, 38], [58, 38], [56, 46], [-14, 46]], '#26303e');
      // Gold shin-plate, top cuff & heel-spur
      poly(ctx, [[-8, -50], [32, -50], [30, -36], [-6, -36]], '#f1c40f', INK_GEO, 2.2);
      fillPoly(ctx, [[-6, -48], [16, -48], [16, -41], [-5, -41]], '#fff3b0');
      poly(ctx, [[12, -32], [28, -32], [24, 14], [10, 12]], '#f1c40f', INK_GEO, 2.0);
      fillPoly(ctx, [[14, -30], [21, -30], [18, 10], [12, 10]], '#ffeaa7');
      // Chamfered steel toe-cap
      poly(ctx, [[34, 16], [62, 32], [58, 40], [30, 40]], '#cbd5e1', INK_GEO, 2.0);
      fillPoly(ctx, [[36, 18], [58, 32], [54, 34], [34, 28]], '#ffffff');
      // Gold heel spur & square bolt rivets
      poly(ctx, [[-16, 26], [-28, 34], [-16, 38]], '#f1c40f', INK_GEO, 1.8);
      squareGlint(ctx, -6, 14, 9, '#f1c40f');
      squareGlint(ctx, -6, 14, 4.5, '#00f5d4');
      squareGlint(ctx, -1, -43, 3.6, '#ffffff');
      squareGlint(ctx, 22, -43, 3.6, '#ffffff');
    },
  },
};
