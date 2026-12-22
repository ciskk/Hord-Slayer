// Hord Slayer — Card Icons Review: Batch 2 (Passives, Aura, Orbitals & Utility — 11 × 3 = 33 icons)
// Directions:
//   A — Selo do Tarô Arcano (minimalist gothic filigree, duotone + ivory + negative space)
//   B — Relíquia Forjada (editorial hard-edge cel-shaded artifact, dynamic 3/4 / diagonal framing)
//   C — Forja Geométrica (in-game hero/pickup/ability visual language)
// Safe frame: centered at (0,0) in 192x192 cell, all art strictly within [-76, +76].

export const BATCH2_META = [
  {
    index: 12,
    id: 'frost_passive',
    title: 'Golpe Criogênico',
    badge: 'Passiva',
    rarity: 'card-rare',
    desc: 'Aumenta a chance de aplicar lentidão e a duração do efeito.',
    captionA: 'Rosa astrolábio de gelo de 6 pontas e núcleo oco',
    captionB: 'Aglomerado glacial de cristais irrompendo da ardósia',
    captionC: 'Prisma de gelo facetado estilo pickupsRenderer',
  },
  {
    index: 13,
    id: 'dmg',
    title: 'Poder Bruto',
    badge: 'Passiva',
    rarity: 'card-common',
    desc: 'Aumenta o dano das suas armas e habilidades.',
    captionA: 'Selo de guerra simétrico em carmesim, ouro e marfim',
    captionB: 'Manopla/rocha de obsidiana rachando com fúria escarlate',
    captionC: 'Cristal de guerra rubi partido por raio dourado',
  },
  {
    index: 14,
    id: 'haste',
    title: 'Fúria Rápida',
    badge: 'Passiva',
    rarity: 'card-rare',
    desc: 'Reduz o intervalo entre os ataques das armas.',
    captionA: 'Tríade de setas cinéticas aladas (>>>) em ouro',
    captionB: 'Arco diagonal duplo de relâmpago dourado em velocidade',
    captionC: 'Dois chevrons facetados em bronze/ouro avançando',
  },
  {
    index: 15,
    id: 'ult_cooldown',
    title: 'Ímpeto Supremo',
    badge: 'Passiva',
    rarity: 'card-rare',
    desc: 'Reduz o tempo de recarga da sua habilidade suprema.',
    captionA: 'Ampulheta astrolábio em meridiano dourado (única do jogo)',
    captionB: 'Relíquia de latão e obsidiana inclinada com areia ametista',
    captionC: 'Ampulheta chanfrada de aço/ouro com cristais violeta',
  },
  {
    index: 16,
    id: 'wings',
    title: 'Asas do Vento',
    badge: 'Passiva',
    rarity: 'card-common',
    desc: 'Aumenta sua velocidade de movimento.',
    captionA: 'Par simétrico de asas finas em V com linhas de vento',
    captionB: 'Asa de falcão/valquíria em perfil com fecho de bronze',
    captionC: 'Asa poligonal escalonada em cristal ciano e ouro',
  },
  {
    index: 17,
    id: 'crit',
    title: 'Foco Letal',
    badge: 'Passiva',
    rarity: 'card-rare',
    desc: 'Aumenta a chance e o dano dos acertos críticos.',
    captionA: 'Retículo gótico de precisão travado em centelha rubi',
    captionB: 'Estilete de aço cravando e estilhaçando um rubi vital',
    captionC: 'Mira octogonal chanfrada convergindo em diamante rubi',
  },
  {
    index: 18,
    id: 'magnet',
    title: 'Ímã Titânico',
    badge: 'Passiva',
    rarity: 'card-common',
    desc: 'Atrai gemas de experiência de uma distância maior.',
    captionA: 'Ferradura gótica em arco atraindo 3 losangos de XP',
    captionB: 'Ímã de ferro e cobalto martelado puxando gemas',
    captionC: 'Ímã angular puxando gemas reais (ciano/verde/ouro)',
  },
  {
    index: 19,
    id: 'aura',
    title: 'Aura Sagrada',
    badge: 'Aura',
    rarity: 'card-rare',
    desc: 'Causa dano periódico aos inimigos próximos.',
    captionA: 'Mandala dourada com estrela celestial de 8 pontas',
    captionB: 'Sol consagrado com raios em cel-shading e arcos de pulso',
    captionC: 'Aura Sagrada vista de cima (anel tracejado + 4 nós)',
  },
  {
    index: 20,
    id: 'orbitals',
    title: 'Bíblias Protetoras',
    badge: 'Bíblias',
    rarity: 'card-rare',
    desc: 'Bíblias giram ao seu redor, causando dano e empurrando inimigos.',
    captionA: 'Códice sagrado aberto em meridiano orbital safira-ouro',
    captionB: 'Grimório aberto em 3/4 com páginas curvas em órbita',
    captionC: 'Par de Bíblias reais orbitando anel azul (playerRenderer)',
  },
  {
    index: 21,
    id: 'armor',
    title: 'Armadura Rúnica',
    badge: 'Passiva',
    rarity: 'card-common',
    desc: 'Aumenta sua vida máxima e sua vida atual.',
    captionA: 'Brasão gótico alto esmeralda/ouro com runa em cruz',
    captionB: 'Escudo de paladino gasto em 3/4 com runa esmeralda viva',
    captionC: 'Broquel chanfrado estilo Sir Roland com núcleo esmeralda',
  },
  {
    index: 22,
    id: 'heal',
    title: 'Poção Alquímica',
    badge: 'Utilidade',
    rarity: 'card-common',
    desc: 'Recupera vida imediatamente considerando modificadores de cura.',
    captionA: 'Ampola sagrada redonda esmeralda com estrela em cruz oca',
    captionB: 'Frasco bojudinho de elixir verde com selo de cera e cruz',
    captionC: 'Frasco octogonal facetado de cristal com elixir esmeralda',
  },
];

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

function diamond(ctx, x, y, rx, ry, fill, stroke = null, lw = 1.6) {
  poly(ctx, [[x, y - ry], [x + rx, y], [x, y + ry], [x - rx, y]], fill, stroke, lw);
}

function star4(ctx, x, y, ro, ri, fill, stroke = null, lw = 1.6) {
  const pts = [];
  for (let i = 0; i < 8; i++) {
    const a = -Math.PI / 2 + i * (Math.PI / 4);
    const r = i % 2 === 0 ? ro : ri;
    pts.push([x + Math.cos(a) * r, y + Math.sin(a) * r]);
  }
  poly(ctx, pts, fill, stroke, lw);
}

function starN(x, y, n, ro, ri, rot = -Math.PI / 2) {
  const pts = [];
  for (let i = 0; i < n * 2; i++) {
    const a = rot + i * (Math.PI / n);
    const r = i % 2 === 0 ? ro : ri;
    pts.push([x + Math.cos(a) * r, y + Math.sin(a) * r]);
  }
  return pts;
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

function arcStroke(ctx, x, y, r, a0, a1, stroke, lw = 2.2, ccw = false) {
  ctx.beginPath();
  ctx.arc(x, y, r, a0, a1, ccw);
  ctx.strokeStyle = stroke;
  ctx.lineWidth = lw;
  ctx.stroke();
}

// Pickup gem helper faithful to pickupsRenderer.lua
function drawFacetedGem(ctx, cx, cy, rx, ry, light, mid, dark) {
  poly(ctx, [[cx, cy - ry], [cx + rx, cy], [cx, cy + ry], [cx - rx, cy]], mid, INK_GEO, 1.8);
  fillPoly(ctx, [[cx, cy - ry + 1], [cx - rx + 1, cy], [cx, cy]], light);
  fillPoly(ctx, [[cx, cy - ry + 1], [cx + rx - 1, cy], [cx, cy]], '#ffffff');
  fillPoly(ctx, [[cx, cy + ry - 1], [cx - rx + 1, cy], [cx, cy]], dark);
  diamond(ctx, cx, cy, rx * 0.32, ry * 0.32, '#ffffff');
}

export const DRAWERS_BATCH2 = {
  // ----------------------------------------------------------
  // 12. frost_passive — Golpe Criogênico
  // ----------------------------------------------------------
  frost_passive: {
    A(ctx) {
      const ice = '#7dd3fc';
      arcStroke(ctx, 0, 0, 46, 0, TAU, rgba(ice, 0.35), 1.6);
      for (let i = 0; i < 6; i++) {
        ctx.save();
        ctx.rotate(i * (TAU / 6));
        line(ctx, 0, -18, 0, -68, i % 2 === 0 ? IVORY : ice, 2.8);
        // Gothic chevron barbs
        poly(ctx, [[0, -48], [15, -56], [0, -40], [-15, -56]], i % 2 === 0 ? ice : rgba(ice, 0.72));
        // Outer diamond needle tick
        diamond(ctx, 0, -68, 4.5, 6.5, IVORY);
        ctx.restore();
      }
      // Hollow hexagonal core
      poly(ctx, hexPts(0, 0, 18), VOID, IVORY, 2.4);
      poly(ctx, hexPts(0, 0, 9), ice);
    },

    B(ctx) {
      // Dark frozen slate base slab
      poly(ctx, [[-48, 36], [-18, 20], [26, 22], [52, 40], [28, 56], [-32, 54]], '#1e293b', INK_SOFT, 2.2);
      fillPoly(ctx, [[-18, 20], [26, 22], [22, 34], [-22, 32]], '#475569');

      // Asymmetric jagged glacial crystal cluster bursting upward
      const drawCrystal = (x, y, ang, w, h, main, lit, dark) => {
        ctx.save();
        ctx.translate(x, y);
        ctx.rotate(ang);
        poly(ctx, [[0, -h], [w, -h * 0.25], [w * 0.8, h * 0.3], [-w * 0.8, h * 0.3], [-w, -h * 0.25]], main, INK_SOFT, 2.0);
        fillPoly(ctx, [[0, -h + 2], [0, h * 0.26], [-w * 0.7, h * 0.26], [-w + 2, -h * 0.24]], lit);
        fillPoly(ctx, [[0, -h + 2], [w - 2, -h * 0.24], [w * 0.7, h * 0.26], [0, h * 0.26]], dark);
        ctx.restore();
      };
      drawCrystal(-26, 16, -0.52, 13, 46, '#0284c7', '#7dd3fc', '#0c4a6e');
      drawCrystal(28, 14, 0.56, 12, 44, '#0284c7', '#bae6fd', '#0c4a6e');
      drawCrystal(-12, 12, -0.18, 15, 58, '#0ea5e9', '#e0faff', '#0369a1');
      drawCrystal(8, 16, 0.16, 18, 72, '#38bdf8', '#f0f9ff', '#0284c7');

      // Razor floating frost splinters
      poly(ctx, [[-48, -26], [-34, -40], [-38, -22]], '#e0faff', INK_SOFT, 1.4);
      poly(ctx, [[46, -24], [58, -42], [54, -20]], '#7dd3fc', INK_SOFT, 1.4);
      diamond(ctx, 36, -48, 3.8, 7, '#ffffff');
    },

    C(ctx) {
      // Faceted 6-point isometric ice prism star
      for (let i = 0; i < 6; i++) {
        ctx.save();
        ctx.rotate(i * (TAU / 6));
        poly(ctx, [[0, -68], [12, -32], [0, -12], [-12, -32]], '#0284c7', INK_GEO, 2.0);
        fillPoly(ctx, [[0, -65], [0, -14], [-9.5, -32]], '#e0faff');
        fillPoly(ctx, [[0, -65], [9.5, -32], [0, -14]], '#38bdf8');
        // Small side angular barbs
        poly(ctx, [[0, -40], [18, -48], [9, -29]], '#7dd3fc', INK_GEO, 1.6);
        poly(ctx, [[0, -40], [-18, -48], [-9, -29]], '#e0faff', INK_GEO, 1.6);
        ctx.restore();
      }
      poly(ctx, hexPts(0, 0, 19), '#0ea5e9', INK_GEO, 2.2);
      fillPoly(ctx, [[0, -17], [15, -8.5], [0, 0], [-15, -8.5]], '#ffffff');
      fillPoly(ctx, [[0, 0], [15, -8.5], [15, 8.5], [0, 17]], '#0284c7');
      squareGlint(ctx, -4, -5, 4.5, '#ffffff');
    },
  },

  // ----------------------------------------------------------
  // 13. dmg — Poder Bruto
  // ----------------------------------------------------------
  dmg: {
    A(ctx) {
      const crim = '#ef4444';
      const gold = '#ffd166';
      // Symmetrical double-pointed war sigil diamond star
      poly(ctx, starN(0, 0, 4, 68, 22), VOID, crim, 2.8);
      poly(ctx, starN(0, 0, 4, 52, 14, -Math.PI / 4), gold);
      // Carved negative-space war chevrons
      diamond(ctx, 0, 0, 20, 20, VOID, IVORY, 2.2);
      poly(ctx, [[0, -12], [9, 0], [0, 12], [-9, 0]], crim);
      diamond(ctx, 0, 0, 3.5, 3.5, IVORY);
      // Precision outer ticks
      line(ctx, -56, 0, -44, 0, IVORY, 2.2);
      line(ctx, 44, 0, 56, 0, IVORY, 2.2);
    },

    B(ctx) {
      // Cracked dark obsidian war-stone splitting apart with fierce crimson/gold fissures
      // Upper-left fractured slab
      poly(ctx, [[-48, -16], [-18, -56], [14, -44], [-4, -12], [-28, 6]], '#272f40', INK_SOFT, 2.2);
      fillPoly(ctx, [[-18, -54], [10, -43], [-4, -16], [-32, -14]], '#4b5568');
      // Right fractured slab
      poly(ctx, [[12, -32], [44, -42], [58, 6], [28, 38], [4, 2]], '#1e2636', INK_SOFT, 2.2);
      fillPoly(ctx, [[14, -30], [42, -39], [52, -4], [20, 4]], '#3f495c');
      // Lower-left heavy slab
      poly(ctx, [[-52, 12], [-20, 12], [6, 26], [-8, 56], [-44, 42]], '#1b2230', INK_SOFT, 2.2);

      // Blazing crimson & molten-gold force rupture tearing clean between slabs
      poly(ctx, [
        [-64, 4], [-22, -4], [-4, -64], [10, -18], [58, -50],
        [22, -2], [66, 24], [14, 16], [16, 62], [-8, 22], [-44, 52], [-18, 10],
      ], '#dc2626', INK_SOFT, 1.8);
      poly(ctx, [
        [-40, 4], [-10, -2], [0, -40], [8, -8], [38, -28],
        [14, 2], [42, 18], [6, 12], [8, 40], [-6, 14], [-28, 34], [-12, 8],
      ], '#f59e0b');
      diamond(ctx, 2, 2, 10, 10, IVORY);
    },

    C(ctx) {
      // Faceted 8-point ruby-crimson war crystal cleaved by stark angular white-gold bolt
      poly(ctx, starN(0, 0, 8, 64, 38), '#991b1b', INK_GEO, 2.2);
      poly(ctx, starN(0, 0, 8, 48, 28), '#ef4444', '#fca5a5', 1.4);
      // Angular upper-left light facet plane
      fillPoly(ctx, [[-34, -22], [0, -56], [20, -20], [0, 8]], '#ff6b6b');
      // Stark angular white-gold lightning bolt cleaving center
      poly(ctx, [[10, -42], [-16, 4], [4, 4], [-12, 42], [22, -6], [2, -6]], '#ffd166', INK_GEO, 2.0);
      fillPoly(ctx, [[7, -33], [-10, 2], [5, 2], [-7, 32], [15, -4], [0, -4]], '#ffffff');
      squareGlint(ctx, -30, -30, 5, '#fff3b0');
      squareGlint(ctx, 32, 30, 4.5, '#fca5a5');
    },
  },

  // ----------------------------------------------------------
  // 14. haste — Fúria Rápida (NO hourglass!)
  // ----------------------------------------------------------
  haste: {
    A(ctx) {
      const gold = '#ffd166';
      const amber = '#d97706';
      // 3 nested sculpted winged chevrons (>>>) accelerating right
      const drawChv = (x, h, w, col, lw) => {
        poly(ctx, [[x - w, -h], [x, -h], [x + w * 0.9, 0], [x, h], [x - w, h], [x - w * 0.1, 0]], col);
        line(ctx, x, -h, x + w * 0.9, 0, IVORY, lw);
      };
      drawChv(-42, 34, 17, amber, 1.6);
      drawChv(-6, 44, 20, gold, 2.0);
      drawChv(36, 54, 22, IVORY, 2.4);
      // Fine horizon speed line threading center
      line(ctx, -68, 0, 12, 0, rgba(IVORY, 0.45), 1.6);
    },

    B(ctx) {
      // Dynamic diagonal twin storm-gold speed arcs + calligraphic sparks
      ctx.beginPath();
      ctx.moveTo(-66, 34);
      ctx.quadraticCurveTo(-20, -28, 34, -52);
      ctx.lineTo(18, -32);
      ctx.quadraticCurveTo(-18, -10, -56, 46);
      ctx.closePath();
      ctx.fillStyle = '#d97706';
      ctx.fill();

      // Main sweeping front lightning-blade bolt (clean razor diagonal)
      poly(ctx, [
        [-58, 52], [-6, -2], [-22, -4], [24, -58], [62, -44],
        [14, -8], [30, -4], [-58, 52],
      ], '#facc15', INK_SOFT, 2.0);
      fillPoly(ctx, [[-40, 34], [2, -6], [-12, -8], [26, -50], [50, -41], [8, -8], [20, -4]], '#fef08a');
      line(ctx, -38, 32, 44, -41, '#ffffff', 2.4);
      // Secondary trailing amber speed bolt
      poly(ctx, [[-34, 58], [8, 22], [18, 24], [-10, 48], [2, 48]], '#f59e0b');
      // Sharp kinetic sparks
      diamond(ctx, 48, 8, 6, 10, IVORY);
      diamond(ctx, -40, -26, 4.5, 8, '#ffd166');
    },

    C(ctx) {
      // Stepped twin angular bronze-and-gold velocity chevrons
      // Back chevron
      poly(ctx, [[-60, -40], [-22, -40], [16, 0], [-22, 40], [-60, 40], [-24, 0]], '#b45309', INK_GEO, 2.2);
      fillPoly(ctx, [[-56, -37], [-24, -37], [10, 0], [-24, 0]], '#f59e0b');
      // Front faceted gold chevron
      poly(ctx, [[-12, -52], [28, -52], [68, 0], [28, 52], [-12, 52], [26, 0]], '#f1c40f', INK_GEO, 2.4);
      fillPoly(ctx, [[-8, -49], [26, -49], [63, 0], [29, 0]], '#fff3b0');
      fillPoly(ctx, [[29, 0], [63, 0], [26, 49], [-8, 49]], '#d97706');
      poly(ctx, [[16, -24], [50, 0], [16, 24], [30, 0]], '#ffffff');
      // Pixel trail sparks
      squareGlint(ctx, -58, -50, 5, '#ffd166');
      squareGlint(ctx, -44, 52, 4.5, '#f59e0b');
    },
  },

  // ----------------------------------------------------------
  // 15. ult_cooldown — Ímpeto Supremo (SOLE hourglass in entire 39-icon set!)
  // ----------------------------------------------------------
  ult_cooldown: {
    A(ctx) {
      const gold = '#ffd166';
      const ameth = '#c084fc';
      // Thin golden astrolabe meridian circle + 4 cardinal diamond ticks
      arcStroke(ctx, 0, 0, 62, 0, TAU, rgba(gold, 0.72), 2.0);
      diamond(ctx, 0, -62, 5, 7, IVORY);
      diamond(ctx, 0, 62, 5, 7, IVORY);
      diamond(ctx, -62, 0, 7, 5, gold);
      diamond(ctx, 62, 0, 7, 5, gold);
      // Minimalist hourglass caps
      line(ctx, -28, -38, 28, -38, gold, 3.6);
      line(ctx, -28, 38, 28, 38, gold, 3.6);
      // Hourglass contour
      poly(ctx, [[-22, -36], [22, -36], [4, 0], [22, 36], [-22, 36], [-4, 0]], VOID, IVORY, 2.2);
      // Luminous violet sand
      fillPoly(ctx, [[-15, -24], [15, -24], [2, -3], [-2, -3]], ameth);
      line(ctx, 0, -3, 0, 22, '#ffffff', 2.2);
      fillPoly(ctx, [[-16, 33], [0, 18], [16, 33]], '#a855f7');
    },

    B(ctx) {
      // Tilted arcane brass-and-obsidian relic hourglass + swirling temporal spark arcs
      arcStroke(ctx, 0, 0, 60, -0.9, 0.5, '#c084fc', 2.4);
      arcStroke(ctx, 0, 0, 60, Math.PI - 0.9, Math.PI + 0.5, '#38bdf8', 2.4);
      poly(ctx, [[52, -38], [62, -46], [56, -30]], '#e9d5ff');
      poly(ctx, [[-52, 38], [-62, 46], [-56, 30]], '#bae6fd');

      ctx.save();
      ctx.rotate(-0.22);
      // Side brass pillar rods
      poly(ctx, [[-34, -40], [-28, -40], [-28, 40], [-34, 40]], '#b45309', INK_SOFT, 1.8);
      poly(ctx, [[28, -40], [34, -40], [34, 40], [28, 40]], '#d9a441', INK_SOFT, 1.8);
      // Glass bulbs
      poly(ctx, [[-26, -38], [26, -38], [26, -24], [6, 0], [26, 24], [26, 38], [-26, 38], [-26, 24], [-6, 0], [-26, -24]], '#181028', '#94a3b8', 2.0);
      // Swirling amethyst sand
      fillPoly(ctx, [[-20, -28], [20, -28], [3.5, -5], [-3.5, -5]], '#a855f7');
      fillPoly(ctx, [[-12, -28], [12, -28], [2, -12]], '#e9d5ff');
      line(ctx, 0, -5, 0, 20, '#ffffff', 2.6);
      fillPoly(ctx, [[-21, 34], [0, 14], [21, 34]], '#9333ea');
      fillPoly(ctx, [[-10, 34], [0, 17], [10, 34]], '#e879f9');
      // Specular glass streaks
      line(ctx, -18, -32, -9, -12, rgba('#ffffff', 0.55), 2.2);
      line(ctx, -18, 30, -10, 16, rgba('#ffffff', 0.45), 2.0);
      // Heavy gilded end caps
      poly(ctx, [[-40, -48], [40, -48], [36, -36], [-36, -36]], '#d9a441', INK_SOFT, 2.0);
      fillPoly(ctx, [[-38, -46], [34, -46], [32, -41], [-36, -41]], '#ffeaa7');
      poly(ctx, [[-36, 36], [36, 36], [40, 48], [-40, 48]], '#b45309', INK_SOFT, 2.0);
      fillPoly(ctx, [[-34, 38], [34, 38], [36, 43], [-36, 43]], '#f1c40f');
      ctx.restore();
    },

    C(ctx) {
      // Architectural chamfered gold-and-steel hourglass with faceted violet crystal chunks
      poly(ctx, [[-30, -42], [30, -42], [30, -24], [8, 0], [30, 24], [30, 42], [-30, 42], [-30, 24], [-8, 0], [-30, -24]], '#161b2c', '#94a3b8', 2.4);
      // Faceted upper crystal fill
      fillPoly(ctx, [[-22, -32], [22, -32], [5, -6], [-5, -6]], '#7c3aed');
      fillPoly(ctx, [[-22, -32], [0, -32], [0, -6], [-5, -6]], '#c084fc');
      // Falling crystal shards
      diamond(ctx, 0, 2, 3.8, 5, '#ffffff');
      diamond(ctx, 0, 13, 3.5, 4.5, '#e879f9');
      // Faceted lower hexagonal crystal mound
      poly(ctx, [[-22, 36], [-12, 22], [0, 16], [12, 22], [22, 36]], '#9333ea', INK_GEO, 1.8);
      fillPoly(ctx, [[-20, 35], [-10, 23], [0, 18], [0, 35]], '#c084fc');
      // Chamfered Roland-style steel & gold caps
      poly(ctx, [[-38, -54], [38, -54], [42, -48], [42, -40], [-42, -40], [-42, -48]], '#57606f', INK_GEO, 2.2);
      fillPoly(ctx, [[-34, -52], [34, -52], [36, -45], [-36, -45]], '#f1c40f');
      poly(ctx, [[-42, 40], [42, 40], [42, 48], [38, 54], [-38, 54], [-42, 48]], '#57606f', INK_GEO, 2.2);
      fillPoly(ctx, [[-36, 42], [36, 42], [34, 49], [-34, 49]], '#d49a1d');
      // Corner rivets
      squareGlint(ctx, -32, -46, 3.5, '#fff3b0');
      squareGlint(ctx, 32, -46, 3.5, '#fff3b0');
      squareGlint(ctx, -32, 46, 3.5, '#fff3b0');
      squareGlint(ctx, 32, 46, 3.5, '#fff3b0');
    },
  },

  // ----------------------------------------------------------
  // 16. wings — Asas do Vento (NO boot!)
  // ----------------------------------------------------------
  wings: {
    A(ctx) {
      const cyan = '#7dd3fc';
      // Symmetrical aerodynamic twin wind-pinions rising in engraved V-crest
      for (const dir of [-1, 1]) {
        ctx.save();
        ctx.scale(dir, 1);
        poly(ctx, [[4, 30], [22, -4], [64, -46], [52, -16], [62, -12], [44, 8], [50, 12], [28, 30], [10, 42]], dir === -1 ? IVORY : cyan);
        line(ctx, 12, 24, 52, -32, VOID, 2.0);
        line(ctx, 18, 28, 46, -4, VOID, 1.8);
        ctx.restore();
      }
      // Thin slipstream wind arcs beneath
      arcStroke(ctx, 0, 26, 44, Math.PI * 0.22, Math.PI * 0.78, rgba(cyan, 0.55), 1.8);
      diamond(ctx, 0, 32, 7, 10, '#ffd166');
      diamond(ctx, 0, 32, 3, 4.5, IVORY);
    },

    B(ctx) {
      // Wind-cut slipstream streaks sweeping behind wing
      line(ctx, -68, -14, -22, -26, rgba('#e0faff', 0.65), 2.2);
      line(ctx, -70, 8, -28, 2, rgba('#7dd3fc', 0.7), 2.2);
      line(ctx, -56, 30, -24, 24, rgba('#38bdf8', 0.55), 1.8);

      // Sweeping single falcon/valkyrie wing (layered hard-edge cel-shaded plumes)
      const plumes = [
        [[-22, 26], [8, -48], [66, -46], [46, -24], [-10, 34]],
        [[-16, 28], [22, -22], [68, -18], [46, 0], [-8, 36]],
        [[-14, 30], [22, 0], [58, 10], [34, 24], [-8, 38]],
        [[-12, 32], [14, 18], [42, 30], [22, 42], [-10, 42]],
      ];
      const cols = ['#0284c7', '#38bdf8', '#7dd3fc', '#e0faff'];
      for (let i = 0; i < plumes.length; i++) {
        poly(ctx, plumes[i], cols[i], INK_SOFT, 1.9);
        const p = plumes[i];
        line(ctx, p[0][0] + 8, p[0][1] - 4, p[2][0] - 8, p[2][1] + 2, rgba('#ffffff', 0.65), 1.8);
      }
      // Antique brass shoulder clasp arch
      ctx.beginPath();
      ctx.moveTo(-42, 34);
      ctx.quadraticCurveTo(-36, -16, -2, -32);
      ctx.quadraticCurveTo(-14, 4, -22, 40);
      ctx.closePath();
      ctx.fillStyle = '#d9a441';
      ctx.fill();
      ctx.strokeStyle = INK_SOFT;
      ctx.lineWidth = 2.0;
      ctx.stroke();
      fillPoly(ctx, [[-38, 28], [-32, -8], [-12, -22], [-22, 10]], '#ffeaa7');
      diamond(ctx, -26, 16, 5, 6.5, '#7dd3fc', INK_SOFT, 1.5);
    },

    C(ctx) {
      // Angular stepped polygonal crystal-steel wing with beveled gold spar
      const blades = [
        [[-22, 18], [14, -46], [66, -46], [42, -26], [-8, 24]],
        [[-18, 22], [22, -24], [64, -20], [42, -2], [-6, 28]],
        [[-16, 26], [18, -2], [52, 8], [32, 22], [-6, 32]],
        [[-14, 30], [10, 18], [36, 28], [18, 42], [-10, 40]],
      ];
      const fills = ['#0369a1', '#0284c7', '#38bdf8', '#bae6fd'];
      for (let i = 0; i < blades.length; i++) {
        poly(ctx, blades[i], fills[i], INK_GEO, 2.1);
        const b = blades[i];
        fillPoly(ctx, [b[0], b[1], b[2], [(b[1][0] + b[3][0]) * 0.5, (b[1][1] + b[3][1]) * 0.5]], rgba('#ffffff', 0.35));
      }
      // Beveled gold wing spar
      poly(ctx, [[-44, 36], [-26, -12], [-2, -32], [-10, 2], [-22, 42]], '#f1c40f', INK_GEO, 2.2);
      fillPoly(ctx, [[-40, 32], [-24, -10], [-8, -24], [-18, 4]], '#fff3b0');
      squareGlint(ctx, -56, -18, 5, '#e0faff');
      squareGlint(ctx, -64, 4, 4.2, '#7dd3fc');
      squareGlint(ctx, -48, 24, 3.8, '#38bdf8');
    },
  },

  // ----------------------------------------------------------
  // 17. crit — Foco Letal
  // ----------------------------------------------------------
  crit: {
    A(ctx) {
      const crim = '#ff4757';
      // Precision gothic diamond reticle
      strokePoly(ctx, [[0, -52], [52, 0], [0, 52], [-52, 0]], rgba(IVORY, 0.85), 2.2);
      strokePoly(ctx, [[0, -34], [34, 0], [0, 34], [-34, 0]], crim, 2.2);
      // 4 razor crosshair spikes piercing frame
      for (let i = 0; i < 4; i++) {
        ctx.save(); ctx.rotate(i * Math.PI / 2);
        poly(ctx, [[0, -70], [4.5, -24], [-4.5, -24]], i % 2 === 0 ? crim : IVORY);
        ctx.restore();
      }
      star4(ctx, 0, 0, 16, 5.2, IVORY);
      diamond(ctx, 0, 0, 5, 5, crim);
    },

    B(ctx) {
      // Shattering crimson ruby weak-point with jagged impact rays bursting from blade tip
      for (let i = 0; i < 6; i++) {
        const a = -0.3 + i * (TAU / 6);
        ctx.save(); ctx.rotate(a);
        poly(ctx, [[16, -3.5], [i % 2 === 0 ? 58 : 44, 0], [16, 3.5]], i % 2 === 0 ? '#ff4757' : '#ffd166');
        ctx.restore();
      }
      // Split crimson ruby gem core
      poly(ctx, [[-18, -16], [0, -24], [18, -12], [12, 16], [0, 26], [-18, 12]], '#991b1b', INK_SOFT, 2.0);
      fillPoly(ctx, [[-16, -14], [0, -22], [2, 2], [-14, 10]], '#ef4444');
      fillPoly(ctx, [[0, -22], [16, -10], [10, 12], [2, 2]], '#dc2626');
      star4(ctx, 2, 4, 12, 3.5, '#ffffff');

      // Razor steel stiletto plunging diagonally dead-center into ruby
      ctx.save();
      ctx.translate(4, 2);
      ctx.rotate(-0.78);
      poly(ctx, [[0, 6], [8.5, -24], [5.5, -42], [-5.5, -42], [-8.5, -24]], '#94a3b8', INK_SOFT, 2.0);
      fillPoly(ctx, [[0, 4], [0, -40], [-6.5, -24]], '#f8fafc');
      poly(ctx, [[-19, -45], [19, -45], [12, -36], [-12, -36]], '#d9a441', INK_SOFT, 1.9);
      poly(ctx, [[-4.2, -66], [4.2, -66], [4.2, -45], [-4.2, -45]], '#334155', INK_SOFT, 1.9);
      diamond(ctx, 0, -68, 5, 5, '#ffd166', INK_SOFT, 1.5);
      ctx.restore();
    },

    C(ctx) {
      // Chamfered octagonal crimson-steel lock-on frame
      strokePoly(ctx, octagonPts(0, 0, 50, 50), '#e74c3c', 4.5);
      strokePoly(ctx, octagonPts(0, 0, 50, 50), '#fca5a5', 1.6);
      // 4 angular triangular brackets converging inward on core
      for (let i = 0; i < 4; i++) {
        ctx.save(); ctx.rotate(i * Math.PI / 2);
        poly(ctx, [[0, -28], [-11, -64], [11, -64]], '#ff4757', INK_GEO, 2.0);
        fillPoly(ctx, [[0, -32], [-7, -60], [0, -60]], '#ffe4e6');
        ctx.restore();
      }
      // Blazing white-ruby faceted diamond core
      drawFacetedGem(ctx, 0, 0, 18, 18, '#ff7675', '#dc2626', '#7f1d1d');
    },
  },

  // ----------------------------------------------------------
  // 18. magnet — Ímã Titânico
  // ----------------------------------------------------------
  magnet: {
    A(ctx) {
      const cyan = '#7dd3fc';
      // Gothic silver-cyan lodestone U arch
      ctx.save();
      ctx.beginPath();
      ctx.moveTo(-34, -26); ctx.lineTo(-34, 14);
      ctx.arc(0, 14, 34, Math.PI, 0, true);
      ctx.lineTo(34, -26);
      ctx.strokeStyle = cyan; ctx.lineWidth = 10; ctx.lineCap = 'butt'; ctx.stroke();
      ctx.strokeStyle = VOID; ctx.lineWidth = 4; ctx.stroke();
      ctx.restore();
      // Pole caps
      poly(ctx, [[-44, -40], [-24, -40], [-24, -24], [-44, -24]], IVORY);
      poly(ctx, [[24, -40], [44, -40], [44, -24], [24, -24]], IVORY);
      // Delicate concentric field arcs
      arcStroke(ctx, 0, -40, 18, Math.PI * 0.1, Math.PI * 0.9, rgba(cyan, 0.55), 1.8);
      arcStroke(ctx, 0, -40, 30, Math.PI * 0.15, Math.PI * 0.85, rgba(IVORY, 0.45), 1.5);
      // 3 tiny diamond XP shards drawn inward
      diamond(ctx, 0, -56, 5.5, 8, '#00f5d4');
      diamond(ctx, -18, -50, 3.8, 5.5, IVORY);
      diamond(ctx, 18, -50, 3.8, 5.5, IVORY);
    },

    B(ctx) {
      ctx.save();
      ctx.translate(-2, 4);
      ctx.rotate(-0.34);
      // Heavy hammered dark-iron & cobalt horseshoe magnet
      const drawU = (lw, col) => {
        ctx.beginPath();
        ctx.moveTo(-32, -26); ctx.lineTo(-32, 16);
        ctx.arc(0, 16, 32, Math.PI, 0, true);
        ctx.lineTo(32, -26);
        ctx.lineCap = 'butt'; ctx.lineWidth = lw; ctx.strokeStyle = col; ctx.stroke();
        ctx.lineCap = 'round';
      };
      drawU(28, INK_SOFT);
      drawU(22, '#1e3a8a');
      ctx.save();
      ctx.beginPath(); ctx.moveTo(-32, -26); ctx.lineTo(-32, 16); ctx.arc(0, 16, 32, Math.PI, Math.PI * 0.5, true);
      ctx.lineCap = 'butt'; ctx.lineWidth = 10; ctx.strokeStyle = '#38bdf8'; ctx.stroke();
      ctx.restore();
      // Riveted steel pole tips
      poly(ctx, [[-44, -40], [-20, -40], [-20, -22], [-44, -22]], '#94a3b8', INK_SOFT, 2.0);
      fillPoly(ctx, [[-42, -38], [-31, -38], [-31, -24], [-42, -24]], '#f8fafc');
      poly(ctx, [[20, -40], [44, -40], [44, -22], [20, -22]], '#94a3b8', INK_SOFT, 2.0);
      fillPoly(ctx, [[22, -38], [33, -38], [33, -24], [22, -24]], '#e2e8f0');
      // Sharp attraction streaks pulling cyan & emerald gems into mouth
      line(ctx, 2, -62, -16, -42, '#00f5d4', 2.0);
      line(ctx, 22, -56, 8, -38, '#2ecc71', 2.0);
      diamond(ctx, 6, -58, 7, 10, '#00f5d4', INK_SOFT, 1.5);
      diamond(ctx, 24, -48, 5.5, 8, '#2ecc71', INK_SOFT, 1.4);
      ctx.restore();
    },

    C(ctx) {
      // Chamfered angular cobalt-steel U-magnet (matches pickupsRenderer.lua gems!)
      poly(ctx, [
        [-46, -24], [-22, -24], [-22, 22], [-10, 34], [10, 34], [22, 22], [22, -24],
        [46, -24], [46, 30], [20, 56], [-20, 56], [-46, 30],
      ], '#0284c7', INK_GEO, 2.4);
      // Left lit bevel + right shadow bevel
      fillPoly(ctx, [[-44, -22], [-24, -22], [-24, 24], [-11, 37], [-20, 54], [-44, 29]], '#38bdf8');
      fillPoly(ctx, [[24, -22], [44, -22], [44, 29], [20, 54], [11, 37], [24, 24]], '#1e3a8a');
      // Crisp beveled metal pole caps
      poly(ctx, [[-48, -40], [-20, -40], [-20, -22], [-48, -22]], '#e2e8f0', INK_GEO, 2.2);
      fillPoly(ctx, [[-46, -38], [-32, -38], [-32, -24], [-46, -24]], '#ffffff');
      poly(ctx, [[20, -40], [48, -40], [48, -22], [20, -22]], '#cbd5e1', INK_GEO, 2.2);
      fillPoly(ctx, [[22, -38], [36, -38], [36, -24], [22, -24]], '#f8fafc');

      // Authentic faceted pickupsRenderer.lua XP gems (cyan, emerald, gold)
      drawFacetedGem(ctx, 0, -48, 8.5, 12, '#7ef9ff', '#00d2d3', '#008b8d');
      drawFacetedGem(ctx, -20, -56, 6.5, 9, '#7bed9f', '#2ecc71', '#1b8a4e');
      drawFacetedGem(ctx, 20, -56, 6.5, 9, '#ffeaa7', '#f1c40f', '#b86d04');
    },
  },

  // ----------------------------------------------------------
  // 19. aura — Aura Sagrada
  // ----------------------------------------------------------
  aura: {
    A(ctx) {
      const gold = '#ffd166';
      // Thin concentric sanctuary rings
      arcStroke(ctx, 0, 0, 62, 0, TAU, rgba(gold, 0.55), 1.8);
      arcStroke(ctx, 0, 0, 48, 0, TAU, IVORY, 2.2);
      // Engraved 8-point celestial star (playerRenderer.lua:123)
      strokePoly(ctx, starN(0, 0, 8, 46, 20), gold, 2.2);
      diamond(ctx, 0, 0, 12, 12, IVORY);
      // 4 cardinal sanctuary nodes
      for (let i = 0; i < 4; i++) {
        const a = i * Math.PI / 2;
        diamond(ctx, Math.cos(a) * 62, Math.sin(a) * 62, 5.5, 5.5, IVORY);
      }
    },

    B(ctx) {
      // Radiant consecrated golden sunburst relic crest (layered hard-edge rays)
      for (let i = 0; i < 8; i++) {
        ctx.save(); ctx.rotate(i * (TAU / 8));
        const len = i % 2 === 0 ? 72 : 56;
        const w = i % 2 === 0 ? 11 : 7.5;
        poly(ctx, [[0, -len], [w, -26], [-w, -26]], i % 2 === 0 ? '#f1c40f' : '#d97706', INK_SOFT, 1.8);
        fillPoly(ctx, [[0, -len + 4], [0, -28], [-w + 2.5, -28]], IVORY);
        ctx.restore();
      }
      // Subtle purification pulse arcs between rays
      for (let i = 0; i < 4; i++) {
        const a = i * (Math.PI / 2) + 0.18;
        arcStroke(ctx, 0, 0, 42, a, a + 1.2, rgba(IVORY, 0.7), 2.0);
      }
      // Central beveled golden solar ring + diamond core
      ctx.fillStyle = VOID;
      ctx.beginPath(); ctx.arc(0, 0, 26, 0, TAU); ctx.fill();
      ctx.strokeStyle = '#ffd166'; ctx.lineWidth = 4.5; ctx.stroke();
      diamond(ctx, 0, 0, 14, 14, '#fef08a', INK_SOFT, 1.8);
      diamond(ctx, 0, 0, 6.5, 6.5, '#ffffff');
    },

    C(ctx) {
      // Diegetic top-down Aura Sagrada (exact playerRenderer.lua:48-128)
      // Filled warm subtle translucent sanctuary floor
      ctx.fillStyle = rgba('#f1c40f', 0.10);
      ctx.beginPath(); ctx.arc(0, 0, 64, 0, TAU); ctx.fill();
      // Outer crisp golden rim
      arcStroke(ctx, 0, 0, 64, 0, TAU, '#f1c40f', 2.8);
      // Inner dashed rune ring
      ctx.save();
      ctx.setLineDash([6, 8]);
      arcStroke(ctx, 0, 0, 50, 0, TAU, rgba('#ffeaa7', 0.78), 2.0);
      ctx.restore();
      // Subtle 8-point floor star
      strokePoly(ctx, starN(0, 0, 8, 36, 18), rgba('#ffd166', 0.65), 1.8);
      // 4 cardinal gold nodes
      for (let i = 0; i < 4; i++) {
        const a = i * Math.PI / 2;
        ctx.fillStyle = '#fff3b0';
        ctx.beginPath(); ctx.arc(Math.cos(a) * 64, Math.sin(a) * 64, 5.2, 0, TAU); ctx.fill();
        ctx.strokeStyle = INK_GEO; ctx.lineWidth = 1.6; ctx.stroke();
      }
      // Faceted sacred sun-diamond core at center
      drawFacetedGem(ctx, 0, 0, 16, 16, '#ffeaa7', '#f1c40f', '#b45309');
    },
  },

  // ----------------------------------------------------------
  // 20. orbitals — Bíblias Protetoras
  // ----------------------------------------------------------
  orbitals: {
    A(ctx) {
      const blue = '#38bdf8';
      const gold = '#ffd166';
      // Thin tilted sapphire-gold orbital meridian
      ctx.save(); ctx.rotate(-0.38);
      ctx.beginPath(); ctx.ellipse(0, 0, 64, 24, 0, Math.PI, TAU);
      ctx.strokeStyle = rgba(blue, 0.72); ctx.lineWidth = 2.4; ctx.stroke();
      ctx.restore();

      // Minimalist open sacred codex
      poly(ctx, [[-34, -22], [0, -14], [34, -22], [34, 20], [0, 28], [-34, 20]], VOID, gold, 2.4);
      line(ctx, 0, -14, 0, 28, gold, 2.2);
      // Clean script strokes
      for (const yy of [-8, 1, 10]) {
        line(ctx, -26, yy - 1, -7, yy + 2, IVORY, 2.0);
        line(ctx, 7, yy + 2, 26, yy - 1, rgba(IVORY, 0.7), 2.0);
      }
      diamond(ctx, 0, 28, 5.5, 7, gold);

      // Front orbital arc overlapping cleanly
      ctx.save(); ctx.rotate(-0.38);
      ctx.beginPath(); ctx.ellipse(0, 0, 64, 24, 0, 0, Math.PI);
      ctx.strokeStyle = gold; ctx.lineWidth = 2.4; ctx.stroke();
      diamond(ctx, 56, 12, 4.5, 4.5, IVORY);
      ctx.restore();
    },

    B(ctx) {
      // Sweeping azure-gold orbital motion arc (matches playerRenderer.lua:235)
      ctx.save(); ctx.rotate(-0.32);
      ctx.beginPath(); ctx.ellipse(0, 4, 62, 24, 0, Math.PI, TAU);
      ctx.strokeStyle = '#3498db'; ctx.lineWidth = 4.2; ctx.stroke();
      ctx.restore();

      // Hand-inked leather-bound gilded grimoire flung open in 3/4
      poly(ctx, [[-44, -20], [0, -11], [44, -20], [46, 22], [0, 32], [-46, 22]], '#1e3a8a', INK_SOFT, 2.2);
      // Gold corner clasps
      poly(ctx, [[-46, -22], [-34, -20], [-34, -12], [-46, -14]], '#f1c40f', INK_SOFT, 1.4);
      poly(ctx, [[34, -20], [46, -22], [46, -14], [34, -12]], '#f1c40f', INK_SOFT, 1.4);
      poly(ctx, [[-47, 14], [-35, 16], [-35, 24], [-47, 22]], '#d49a1d', INK_SOFT, 1.4);
      poly(ctx, [[35, 16], [47, 14], [47, 22], [35, 24]], '#d49a1d', INK_SOFT, 1.4);
      // Curling cream parchment open pages
      ctx.beginPath();
      ctx.moveTo(0, -11); ctx.quadraticCurveTo(-18, -32, -38, -22);
      ctx.lineTo(-39, 15); ctx.quadraticCurveTo(-18, 8, 0, 24);
      ctx.closePath(); ctx.fillStyle = '#fef3c7'; ctx.fill(); ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 1.8; ctx.stroke();
      ctx.beginPath();
      ctx.moveTo(0, -11); ctx.quadraticCurveTo(18, -32, 38, -22);
      ctx.lineTo(39, 15); ctx.quadraticCurveTo(18, 8, 0, 24);
      ctx.closePath(); ctx.fillStyle = '#e2e8f0'; ctx.fill(); ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 1.8; ctx.stroke();
      // Glowing sapphire runes on pages
      for (const off of [-8, 1, 9]) {
        line(ctx, -29, off - 2, -9, off + 2, '#0284c7', 2.4);
        line(ctx, 9, off + 2, 29, off - 2, '#2563eb', 2.4);
      }
      // Gold bookmark ribbon & spine gem
      poly(ctx, [[-4, -11], [4, -11], [3, 2], [0, 7], [-3, 2]], '#f1c40f', INK_SOFT, 1.4);

      // Front glowing orbital streak
      ctx.save(); ctx.rotate(-0.32);
      ctx.beginPath(); ctx.ellipse(0, 4, 62, 24, 0, 0.15, Math.PI - 0.15);
      ctx.strokeStyle = '#ffd166'; ctx.lineWidth = 4.2; ctx.stroke();
      ctx.beginPath(); ctx.ellipse(0, 4, 62, 24, 0, 0.55, Math.PI - 0.55);
      ctx.strokeStyle = '#ffffff'; ctx.lineWidth = 1.8; ctx.stroke();
      ctx.restore();
    },

    C(ctx) {
      // Diegetic in-game orbital pair (exact playerRenderer.lua:229-275 sapphire ring + 2 Bibles)
      arcStroke(ctx, 0, 0, 50, 0, TAU, rgba('#3498db', 0.72), 2.8);
      ctx.save();
      ctx.setLineDash([5, 6]);
      arcStroke(ctx, 0, 0, 38, 0, TAU, rgba('#7dd3fc', 0.45), 1.6);
      ctx.restore();
      // Diagonal linking beam matching playerRenderer.lua:264
      line(ctx, -38, -28, 38, 28, rgba('#3498db', 0.5), 1.8);
      // Central diamond player marker
      diamond(ctx, 0, 0, 6.5, 6.5, '#0f172a', '#ffd166', 2.0);

      // Two crisp geometric open Bibles orbiting opposite each other
      const drawMiniBible = (x, y, rot) => {
        ctx.save();
        ctx.translate(x, y);
        ctx.rotate(rot);
        poly(ctx, [[-22, -16], [22, -16], [22, 16], [-22, 16]], '#1e3a8a', INK_GEO, 2.2);
        fillPoly(ctx, [[-18, -12], [-2, -12], [-2, 12], [-18, 12]], '#fef9c3');
        fillPoly(ctx, [[2, -12], [18, -12], [18, 12], [2, 12]], '#e2e8f0');
        line(ctx, 0, -15, 0, 15, '#f1c40f', 2.6);
        line(ctx, -14, -4, -6, -4, '#3498db', 2.0);
        line(ctx, -14, 3, -6, 3, '#3498db', 2.0);
        line(ctx, 6, -4, 14, -4, '#3498db', 2.0);
        line(ctx, 6, 3, 14, 3, '#3498db', 2.0);
        ctx.restore();
      };
      drawMiniBible(-34, -22, -0.25);
      drawMiniBible(34, 22, 0.25);
    },
  },

  // ----------------------------------------------------------
  // 21. armor — Armadura Rúnica
  // ----------------------------------------------------------
  armor: {
    A(ctx) {
      const emer = '#2ecc71';
      const gold = '#ffd166';
      // Tall aristocratic gothic heater shield
      const outer = [[0, -64], [46, -48], [42, 4], [24, 40], [0, 64], [-24, 40], [-42, 4], [-46, -48]];
      const inner = [[0, -50], [34, -38], [30, 2], [16, 30], [0, 48], [-16, 30], [-30, 2], [-34, -38]];
      poly(ctx, outer, VOID, gold, 2.8);
      poly(ctx, inner, rgba(emer, 0.24), emer, 2.0);
      // Carved sacred cross-rune
      line(ctx, 0, -34, 0, 32, IVORY, 3.2);
      line(ctx, -18, -10, 18, -10, IVORY, 3.2);
      diamond(ctx, 0, -10, 7.5, 9.5, emer, IVORY, 1.8);
    },

    B(ctx) {
      // Battle-worn forged paladin kite-shield in 3/4 angle
      ctx.save();
      ctx.rotate(-0.14);
      const outer = [[0, -62], [44, -44], [42, 2], [26, 38], [0, 62], [-26, 38], [-42, 2], [-44, -44]];
      poly(ctx, outer, '#92400e', INK_SOFT, 2.4);
      fillPoly(ctx, [[0, -60], [0, 60], [-25, 37], [-40, 2], [-42, -43]], '#d9a441');
      // Hammered steel inner plate
      const inner = [[0, -49], [34, -35], [32, 0], [18, 29], [0, 48], [-18, 29], [-32, 0], [-34, -35]];
      poly(ctx, inner, '#334155', INK_SOFT, 2.0);
      fillPoly(ctx, [[0, -47], [0, 46], [-17, 28], [-30, 0], [-32, -34]], '#64748b');
      // Glowing emerald vitality rune etched across face
      line(ctx, 0, -32, 0, 30, '#10b981', 5.2);
      line(ctx, -17, -10, 17, -10, '#10b981', 5.2);
      line(ctx, 0, -30, 0, 28, '#a7f3d0', 2.0);
      line(ctx, -15, -10, 15, -10, '#a7f3d0', 2.0);
      diamond(ctx, 0, -10, 7.5, 9.5, '#34d399', INK_SOFT, 1.5);
      // Subtle sword-scratch nicks on armor plate
      line(ctx, -22, -24, -10, -16, '#cbd5e1', 1.4);
      line(ctx, 14, 14, 24, 2, '#94a3b8', 1.4);
      ctx.restore();
    },

    C(ctx) {
      // Chamfered angular runic buckler matching Sir Roland's steel/gold plate
      const outer = [[0, -60], [48, -42], [48, 0], [28, 38], [0, 60], [-28, 38], [-48, 0], [-48, -42]];
      poly(ctx, outer, '#57606f', INK_GEO, 2.4);
      fillPoly(ctx, [[0, -58], [0, 58], [-27, 36], [-46, 0], [-46, -41]], '#8f9fb2');
      // Gold chamfered trim band
      strokePoly(ctx, [[0, -48], [38, -33], [38, -2], [21, 29], [0, 46], [-21, 29], [-38, -2], [-38, -33]], '#f1c40f', 4.5);
      // Square rivets
      squareGlint(ctx, -37, -33, 4.5, '#fff3b0');
      squareGlint(ctx, 37, -33, 4.5, '#fff3b0');
      squareGlint(ctx, -37, -2, 4.5, '#f1c40f');
      squareGlint(ctx, 37, -2, 4.5, '#f1c40f');
      // Faceted emerald crystal core
      drawFacetedGem(ctx, 0, -4, 18, 24, '#7bed9f', '#2ecc71', '#1b8a4e');
    },
  },

  // ----------------------------------------------------------
  // 22. heal — Poção Alquímica (round emerald vitality bottle — distinct from Valéria!)
  // ----------------------------------------------------------
  heal: {
    A(ctx) {
      const emer = '#34d399';
      const gold = '#ffd166';
      // Sleek round sacred ampoule-chalice
      ctx.fillStyle = VOID;
      ctx.beginPath(); ctx.arc(0, 14, 39, 0, TAU); ctx.fill();
      ctx.strokeStyle = IVORY; ctx.lineWidth = 2.6; ctx.stroke();
      // Clean emerald liquid fill lower 70%
      ctx.save();
      ctx.beginPath(); ctx.arc(0, 14, 36, 0, TAU); ctx.clip();
      fillPoly(ctx, [[-40, 2], [40, 2], [40, 56], [-40, 56]], '#059669');
      line(ctx, -36, 2, 36, 2, '#a7f3d0', 2.4);
      ctx.restore();
      // Hollow 4-point cross-star emblem inside
      poly(ctx, [[-5, 2], [5, 2], [5, 11], [14, 11], [14, 21], [5, 21], [5, 30], [-5, 30], [-5, 21], [-14, 21], [-14, 11], [-5, 11]], IVORY);
      // Slender golden neck & stopper
      poly(ctx, [[-11, -38], [11, -38], [11, -24], [-11, -24]], VOID, gold, 2.2);
      line(ctx, -16, -38, 16, -38, gold, 3.0);
      diamond(ctx, 0, -49, 6, 9, emer, IVORY, 1.5);
    },

    B(ctx) {
      // Round-bellied apothecary vitality bottle with crimson wax seal & cord
      poly(ctx, [[-10, -40], [10, -40], [11, -18], [-11, -18]], '#1e293b', INK_SOFT, 2.0);
      ctx.beginPath(); ctx.arc(0, 14, 41, 0, TAU);
      ctx.fillStyle = '#0f2622'; ctx.fill();
      ctx.save();
      ctx.beginPath(); ctx.arc(0, 14, 39, 0, TAU); ctx.clip();
      fillPoly(ctx, [[-44, -2], [44, -2], [44, 60], [-44, 60]], '#059669');
      fillPoly(ctx, [[0, -2], [44, -2], [44, 60], [0, 60]], '#047857');
      fillPoly(ctx, [[-38, -2], [38, -2], [38, 4], [-38, 4]], '#a7f3d0');
      // Hard cel-shaded glass specular wedge
      ctx.fillStyle = rgba('#ffffff', 0.40);
      ctx.beginPath(); ctx.ellipse(-18, 6, 6.5, 15, 0.42, 0, TAU); ctx.fill();
      ctx.restore();
      ctx.beginPath(); ctx.arc(0, 14, 41, 0, TAU);
      ctx.strokeStyle = INK_SOFT; ctx.lineWidth = 2.4; ctx.stroke();

      // Cork + crimson wax seal draped over neck
      poly(ctx, [[-9, -56], [9, -56], [8, -39], [-8, -39]], '#92400e', INK_SOFT, 1.8);
      poly(ctx, [[-14, -41], [14, -41], [14, -33], [-14, -33]], '#dc2626', INK_SOFT, 1.6);
      poly(ctx, [[-12, -24], [12, -24], [16, -15], [-16, -15]], '#d9a441', INK_SOFT, 1.8);
      // Engraved gold-rimmed white cross medallion on belly
      poly(ctx, [[-5.5, 0], [5.5, 0], [5.5, 9], [14.5, 9], [14.5, 20], [5.5, 20], [5.5, 29], [-5.5, 29], [-5.5, 20], [-14.5, 20], [-14.5, 9], [-5.5, 9]], '#ecfdf5', INK_SOFT, 1.8);
    },

    C(ctx) {
      // Faceted octagonal crystal healing flask
      const body = octagonPts(0, 14, 42, 42, Math.PI / 8);
      poly(ctx, body, '#102422', INK_GEO, 2.4);
      // Faceted emerald fill inside
      const inner = octagonPts(0, 14, 38, 38, Math.PI / 8);
      ctx.save();
      polyPath(ctx, inner); ctx.clip();
      fillPoly(ctx, [[-44, -4], [44, -4], [44, 60], [-44, 60]], '#2ecc71');
      fillPoly(ctx, [[0, -4], [44, -4], [44, 60], [0, 60]], '#1b8a4e');
      fillPoly(ctx, [[-40, -4], [40, -4], [40, 2], [-40, 2]], '#b8ffd0');
      ctx.restore();
      strokePoly(ctx, body, INK_GEO, 2.4);
      // Neck collar & cork
      poly(ctx, [[-13, -38], [13, -38], [16, -24], [-16, -24]], '#f1c40f', INK_GEO, 2.2);
      poly(ctx, [[-8.5, -52], [8.5, -52], [7.5, -38], [-7.5, -38]], '#a16207', INK_GEO, 2.0);
      // Crisp white geometric + emblem & crystal glint
      poly(ctx, [[-5.5, 0], [5.5, 0], [5.5, 9], [14.5, 9], [14.5, 20], [5.5, 20], [5.5, 29], [-5.5, 29], [-5.5, 20], [-14.5, 20], [-14.5, 9], [-5.5, 9]], '#ffffff', INK_GEO, 1.8);
      squareGlint(ctx, -20, -4, 6, '#ffffff');
    },
  },
};
