/**
 * love-app/tools/skins/enemies/shielded.mjs
 * #15 — Guardião Blindado (SHIELDED) — Lote 4: Legião Blindada, Cárcere & Cerco
 * Neo-Arcane / Gothic Ink overhaul (3/4 armored knight facing +X):
 * - Articulated cold-steel greaves, pointed kneepads & sabatons beneath a tattered funerary tunic
 * - Faceted cold-steel cuirass, segmented tassets, riveted leather belt & aged-gold buckle
 * - Firmly anchored 3-lame laminated left pauldron (replaces floating legacy triangle)
 * - Sculpted Gothic sallet/greathelm with brass dorsal crest, segmented gorget & recessed visor
 *   slit that lights with a contained amber-gold ember during WINDUP and STRIKE
 * - Full-length iron-shod spear with butt-cap behind the back, crossguard, subtle banner tassel
 *   & leaf-shaped cold-steel blade (always readable past the shield in CHASE, WINDUP & STRIKE!)
 * - Dominant beveled Gothic tower shield with 100% clipped interior plates, central gold ridge,
 *   embossed diamond heraldry, 6 inked rivets, subtle battle notches & crisp INK re-stroke
 *
 * Envelope guardrail: baseRadius=16, MOB_CELL=160, prefScale=2.375, maxHalf=72 px (1.8947 u).
 * All pixels across all 8 frames stay strictly inside X ∈ [-1.45, +1.82], Y ∈ [-1.32, +1.22]
 * so scaleFactor=2.375 locks uniformly across CHASE:0..5, WINDUP & STRIKE (fixes legacy 2.002 bug!).
 */

import { getSkinCtx, getSkinFrameCount } from '../skinContext.mjs';
import {
  INK,
  INK_SOFT,
  isFlash,
  beginSkin,
  endSkin,
  poly,
  shadedPoly,
  pathFillStroke,
  inkLine,
  makeLinearGrad,
  metalRivet,
  flashRamp,
} from '../skinStyle.mjs';

const STEEL = ['#8fb6d1', '#4d7396', '#1e304a'];
const STEEL_RIM = ['#c7dfee', '#7da2be', '#375270'];
const IRON = ['#495870', '#253145', '#101724'];
const TUNIC = ['#3a4b63', '#1e293b', '#0d1420'];
const GOLD = ['#fae08c', '#d8a53a', '#7c5316'];
const BLADE = ['#e6eff5', '#9ab4c7', '#445c73'];
const STRIKE_GOLD = ['#fff3c4', '#f2b841', '#9c5f14'];

function traceShield(c) {
  c.moveTo(0.02, -0.76);
  c.lineTo(0.54, -1.04);
  c.lineTo(1.02, -0.75);
  c.quadraticCurveTo(1.00, -0.10, 0.96, 0.46);
  c.quadraticCurveTo(0.76, 0.80, 0.52, 1.02);
  c.quadraticCurveTo(0.28, 0.86, 0.06, 0.66);
  c.quadraticCurveTo(0.00, -0.04, 0.02, -0.76);
  c.closePath();
}

function drawTunicTail(ctx, sway, flash) {
  const [tL, tM, tS] = flashRamp(flash, ...TUNIC);
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.56, 0.16);
      c.lineTo(-0.24, 0.16);
      c.lineTo(-0.22 + sway * 0.2, 0.78);
      c.lineTo(-0.40 + sway * 0.3, 0.70);
      c.lineTo(-0.54 + sway * 0.4, 0.86);
      c.lineTo(-0.68 + sway * 0.4, 0.72);
      c.lineTo(-0.78 + sway * 0.45, 0.80);
      c.quadraticCurveTo(-0.66, 0.46, -0.56, 0.16);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.76, 0.16, -0.22, 0.86, tL, tM, tS),
    INK,
    0.052
  );
  if (!flash) {
    inkLine(ctx, [[-0.50, 0.24], [-0.56 + sway * 0.35, 0.74]], INK_SOFT, 0.026);
    inkLine(ctx, [[-0.38, 0.24], [-0.40 + sway * 0.25, 0.64]], 'rgba(143, 182, 209, 0.22)', 0.02);
  }
}

function drawLegs(ctx, stride, windup, strike, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...STEEL);
  const [irL, irM, irS] = flashRamp(flash, ...IRON);
  const [srL, srM] = flashRamp(flash, ...STEEL_RIM);

  const backFootX = windup ? -0.44 : (strike ? -0.42 : (-0.36 - stride * 0.14));
  const backLift = (windup || strike) ? 0 : Math.max(0, -stride) * 0.055;
  const frontFootX = windup ? 0.12 : (strike ? 0.22 : (0.08 + stride * 0.14));
  const frontLift = (windup || strike) ? 0 : Math.max(0, stride) * 0.055;

  // Rear leg (darker recessed iron + steel shin)
  const bx = backFootX;
  const by = -backLift;
  // Thigh
  shadedPoly(
    ctx,
    [[-0.46, 0.34], [-0.18, 0.34], [bx + 0.14, 0.66 + by * 0.5], [bx - 0.14, 0.66 + by * 0.5]],
    irL, irM, irS, INK, 0.048
  );
  // Greave
  shadedPoly(
    ctx,
    [[bx - 0.15, 0.60 + by * 0.5], [bx + 0.14, 0.60 + by * 0.5], [bx + 0.12, 0.90 + by], [bx - 0.18, 0.90 + by]],
    irL, irM, irS, INK, 0.05
  );
  // Rear sabaton
  shadedPoly(
    ctx,
    [[bx - 0.20, 0.88 + by], [bx + 0.14, 0.88 + by], [bx + 0.24, 0.99 + by], [bx - 0.22, 1.00 + by]],
    irM, irS, '#0a0f18', INK, 0.05
  );
  // Rear kneepad
  shadedPoly(
    ctx,
    [[bx - 0.12, 0.54 + by * 0.5], [bx + 0.14, 0.54 + by * 0.5], [bx + 0.18, 0.64 + by * 0.5], [bx - 0.06, 0.70 + by * 0.5], [bx - 0.15, 0.62 + by * 0.5]],
    stM, stS, irS, INK, 0.042
  );

  // Front leg (lit cold-steel greave + pointed kneepad + sabaton)
  const fx = frontFootX;
  const fy = -frontLift;
  // Thigh
  shadedPoly(
    ctx,
    [[-0.14, 0.34], [0.16, 0.34], [fx + 0.16, 0.66 + fy * 0.5], [fx - 0.14, 0.66 + fy * 0.5]],
    stL, stM, stS, INK, 0.05
  );
  // Greave
  shadedPoly(
    ctx,
    [[fx - 0.14, 0.60 + fy * 0.5], [fx + 0.16, 0.60 + fy * 0.5], [fx + 0.14, 0.90 + fy], [fx - 0.16, 0.90 + fy]],
    stL, stM, stS, INK, 0.052
  );
  // Sabaton with pointed toe
  shadedPoly(
    ctx,
    [[fx - 0.18, 0.88 + fy], [fx + 0.16, 0.88 + fy], [fx + 0.30, 1.00 + fy], [fx - 0.18, 1.02 + fy]],
    stM, stS, irS, INK, 0.052
  );
  // Pointed steel kneepad
  shadedPoly(
    ctx,
    [[fx - 0.13, 0.53 + fy * 0.5], [fx + 0.15, 0.53 + fy * 0.5], [fx + 0.22, 0.63 + fy * 0.5], [fx + 0.02, 0.72 + fy * 0.5], [fx - 0.15, 0.63 + fy * 0.5]],
    srL, srM, stS, INK, 0.044
  );
  if (!flash) {
    inkLine(ctx, [[fx - 0.06, 0.70 + fy * 0.5], [fx - 0.08, 0.86 + fy]], 'rgba(220, 238, 250, 0.45)', 0.024);
    inkLine(ctx, [[fx + 0.02, 0.92 + fy], [fx + 0.22, 0.98 + fy]], 'rgba(199, 223, 238, 0.36)', 0.02);
  }
}

function drawTorsoAndPauldron(ctx, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...STEEL);
  const [srL, srM, srS] = flashRamp(flash, ...STEEL_RIM);
  const [irL, irM, irS] = flashRamp(flash, ...IRON);
  const [gL, gM, gS] = flashRamp(flash, ...GOLD);

  // Faceted Gothic cuirass
  shadedPoly(
    ctx,
    [[-0.56, -0.50], [0.16, -0.56], [0.26, -0.16], [0.20, 0.28], [-0.46, 0.30], [-0.58, -0.14]],
    stL, stM, stS, INK, 0.062
  );

  if (!flash) {
    // Cool shadow plane on right side of chest
    poly(
      ctx,
      [[-0.08, -0.52], [0.14, -0.53], [0.24, -0.16], [0.17, 0.25], [-0.06, 0.27]],
      'rgba(14, 24, 42, 0.38)',
      null,
      0
    );
    // Chest ridge specular line
    inkLine(ctx, [[-0.08, -0.48], [-0.06, 0.14]], 'rgba(218, 238, 252, 0.45)', 0.024);
    // Subtle chest plate articulation seam
    inkLine(ctx, [[-0.52, -0.18], [-0.08, -0.06], [0.22, -0.18]], INK_SOFT, 0.028);
  }

  // Segmented tassets / faulds below waist
  shadedPoly(
    ctx,
    [[-0.50, 0.26], [-0.14, 0.26], [-0.14, 0.48], [-0.54, 0.44]],
    stM, stS, irS, INK, 0.044
  );
  shadedPoly(
    ctx,
    [[-0.12, 0.26], [0.22, 0.24], [0.25, 0.45], [-0.10, 0.48]],
    irL, irM, irS, INK, 0.044
  );
  if (!flash) {
    inkLine(ctx, [[-0.49, 0.36], [-0.16, 0.37]], INK_SOFT, 0.022);
    inkLine(ctx, [[-0.10, 0.36], [0.22, 0.35]], INK_SOFT, 0.022);
  }

  // Riveted dark leather belt & aged-gold central buckle
  shadedPoly(
    ctx,
    [[-0.52, 0.16], [0.22, 0.15], [0.21, 0.28], [-0.50, 0.29]],
    irL, irM, irS, INK, 0.046
  );
  shadedPoly(
    ctx,
    [[-0.22, 0.12], [-0.02, 0.12], [-0.02, 0.31], [-0.22, 0.31]],
    gL, gM, gS, INK, 0.04
  );
  if (!flash) {
    poly(ctx, [[-0.16, 0.18], [-0.08, 0.18], [-0.08, 0.25], [-0.16, 0.25]], irS, null, 0);
    metalRivet(ctx, -0.38, 0.22, 0.026, srL);
    metalRivet(ctx, 0.10, 0.21, 0.026, srL);
  }

  // Left arm armored rerebrace anchored under pauldron
  shadedPoly(
    ctx,
    [[-0.68, -0.26], [-0.40, -0.26], [-0.36, 0.14], [-0.62, 0.18]],
    irL, irM, irS, INK, 0.046
  );

  // Laminated 3-lame left pauldron (firmly seated on shoulder)
  // Bottom lame
  shadedPoly(
    ctx,
    [[-0.78, -0.36], [-0.28, -0.34], [-0.24, -0.16], [-0.68, -0.14]],
    stM, stS, irS, INK, 0.048
  );
  // Middle lame
  shadedPoly(
    ctx,
    [[-0.84, -0.54], [-0.28, -0.50], [-0.26, -0.30], [-0.74, -0.30]],
    stL, stM, stS, INK, 0.05
  );
  // Upper main lame with subtle gold trim edge
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.84, -0.64);
      c.quadraticCurveTo(-0.56, -0.78, -0.22, -0.56);
      c.lineTo(-0.22, -0.38);
      c.quadraticCurveTo(-0.52, -0.44, -0.82, -0.46);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.84, -0.74, -0.22, -0.38, srL, srM, srS),
    INK,
    0.054
  );
  if (!flash) {
    inkLine(ctx, [[-0.80, -0.60], [-0.24, -0.54]], gM, 0.032);
    metalRivet(ctx, -0.70, -0.49, 0.028, srL);
    metalRivet(ctx, -0.34, -0.44, 0.028, srL);
  }
}

function drawHelmAndGorget(ctx, windup, strike, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...STEEL);
  const [srL, srM, srS] = flashRamp(flash, ...STEEL_RIM);
  const [irL, irM, irS] = flashRamp(flash, ...IRON);
  const [gL, gM, gS] = flashRamp(flash, ...GOLD);

  // Segmented gorget protecting neck/collar
  shadedPoly(
    ctx,
    [[-0.38, -0.52], [0.18, -0.54], [0.22, -0.36], [-0.34, -0.34]],
    srL, stM, stS, INK, 0.048
  );
  if (!flash) {
    inkLine(ctx, [[-0.34, -0.44], [0.18, -0.45]], INK_SOFT, 0.024);
    metalRivet(ctx, -0.10, -0.45, 0.028, gL);
  }

  // Brass dorsal crest along top of sallet/greathelm
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.32, -0.96);
      c.quadraticCurveTo(-0.08, -1.16, 0.16, -0.96);
      c.lineTo(0.10, -0.84);
      c.lineTo(-0.28, -0.86);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.28, -1.12, 0.14, -0.86, gL, gM, gS),
    INK,
    0.046
  );

  // Main Gothic helm shell (beveled greathelm/sallet silhouette)
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.44, -0.46);
      c.lineTo(-0.38, -0.90);
      c.quadraticCurveTo(-0.08, -1.08, 0.24, -0.92);
      c.lineTo(0.30, -0.74);
      c.lineTo(0.24, -0.48);
      c.lineTo(-0.04, -0.40);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.42, -1.04, 0.30, -0.44, srL, stM, stS),
    INK,
    0.058
  );

  if (!flash) {
    // Cool right cheek shadow plane
    poly(
      ctx,
      [[0.02, -0.96], [0.23, -0.90], [0.29, -0.74], [0.23, -0.49], [0.00, -0.42]],
      'rgba(14, 24, 42, 0.36)',
      null,
      0
    );
    // Gold brow trim across helm
    inkLine(ctx, [[-0.36, -0.84], [-0.02, -0.90], [0.26, -0.81]], gM, 0.036);
    // Top-left specular highlight
    inkLine(ctx, [[-0.32, -0.90], [-0.06, -1.00]], 'rgba(235, 246, 255, 0.60)', 0.028);
  }

  // Deeply recessed visor slit
  poly(
    ctx,
    [[-0.14, -0.80], [0.28, -0.79], [0.27, -0.69], [-0.14, -0.70]],
    flash ? '#ffffff' : '#080c14',
    INK,
    0.034
  );

  // Subtle breather slots below visor
  if (!flash) {
    inkLine(ctx, [[0.02, -0.60], [0.10, -0.58]], irS, 0.026);
    inkLine(ctx, [[0.14, -0.61], [0.20, -0.59]], irS, 0.026);
    inkLine(ctx, [[0.04, -0.53], [0.12, -0.51]], irS, 0.024);

    // Contained amber-gold visor ember on WINDUP & STRIKE (no blurry radial glow!)
    if (windup || strike) {
      const intense = strike ? 1.0 : 0.85;
      poly(
        ctx,
        [[0.00, -0.77], [0.24, -0.77], [0.22, -0.71], [0.02, -0.71]],
        `rgba(245, 182, 56, ${0.9 * intense})`,
        null,
        0
      );
      poly(
        ctx,
        [[0.07, -0.758], [0.20, -0.758], [0.19, -0.728], [0.08, -0.728]],
        '#fff3bf',
        null,
        0
      );
    } else {
      // Faint cold-steel slit glint in CHASE
      inkLine(ctx, [[0.04, -0.745], [0.18, -0.745]], 'rgba(182, 214, 236, 0.42)', 0.022);
    }
  }
}

function drawSpear(ctx, windup, strike, bob, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON);
  const [gL, gM, gS] = flashRamp(flash, ...GOLD);
  const [bL, bM, bS] = flashRamp(flash, ...BLADE);
  const [tL, tM, tS] = flashRamp(flash, ...TUNIC);
  const [sgL, sgM] = flashRamp(flash, ...STRIKE_GOLD);

  // Guardrail: blade tip stays strictly <= 1.74 (strike gleams <= 1.79) so scaleFactor=2.375 locks!
  const tipX = strike ? 1.74 : (windup ? 1.24 : 1.48);
  const buttX = strike ? -0.68 : (windup ? -1.06 : -0.84);
  const spearY = strike ? -0.34 : (windup ? -0.44 : (-0.36 - bob * 0.4));
  const bladeLen = 0.42;
  const collarX = tipX - bladeLen;

  // Rear butt-cap (gives physical shaft continuity behind the body)
  shadedPoly(
    ctx,
    [[buttX - 0.14, spearY], [buttX + 0.02, spearY - 0.06], [buttX + 0.02, spearY + 0.06]],
    irL, irM, irS, INK, 0.04
  );

  // Full iron-shod spear shaft running behind torso & shield
  shadedPoly(
    ctx,
    [[buttX, spearY - 0.048], [collarX + 0.02, spearY - 0.042], [collarX + 0.02, spearY + 0.042], [buttX, spearY + 0.048]],
    irL, irM, irS, INK, 0.042
  );

  // Small weathered pennant tassel tucked right behind the guard collar (compact envelope)
  const tasX = collarX - 0.08;
  const flutter = strike ? -0.04 : (windup ? 0.05 : bob * 0.8);
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(tasX, spearY + 0.04);
      c.lineTo(tasX + 0.10, spearY + 0.04);
      c.lineTo(tasX + 0.06 + flutter, spearY + 0.25);
      c.lineTo(tasX + flutter, spearY + 0.18);
      c.lineTo(tasX - 0.08 + flutter, spearY + 0.27);
      c.closePath();
    },
    makeLinearGrad(ctx, tasX - 0.06, spearY + 0.04, tasX + 0.08, spearY + 0.27, tL, tM, tS),
    INK,
    0.036
  );

  // Forged aged-gold crossguard collar at blade base
  shadedPoly(
    ctx,
    [[collarX - 0.05, spearY - 0.16], [collarX + 0.05, spearY - 0.12], [collarX + 0.05, spearY + 0.12], [collarX - 0.05, spearY + 0.16]],
    gL, gM, gS, INK, 0.042
  );

  // Leaf-shaped cold-steel spear blade (upper lit facet + lower shaded facet)
  shadedPoly(
    ctx,
    [[collarX + 0.03, spearY - 0.06], [collarX + 0.14, spearY - 0.135], [tipX, spearY], [collarX + 0.03, spearY]],
    flash ? '#ffffff' : bL,
    flash ? '#eef6ff' : bM,
    flash ? '#c8e5ff' : bM,
    INK,
    0.042
  );
  shadedPoly(
    ctx,
    [[collarX + 0.03, spearY], [tipX, spearY], [collarX + 0.14, spearY + 0.135], [collarX + 0.03, spearY + 0.06]],
    flash ? '#eef6ff' : bM,
    flash ? '#dcecff' : bS,
    flash ? '#c8e5ff' : '#26384a',
    INK,
    0.042
  );

  if (!flash) {
    // Crisp central blade ridge
    inkLine(ctx, [[collarX + 0.05, spearY], [tipX - 0.04, spearY]], 'rgba(244, 250, 255, 0.72)', 0.02);

    // Subtle edge glint on WINDUP
    if (windup) {
      inkLine(ctx, [[collarX + 0.16, spearY - 0.10], [tipX - 0.04, spearY - 0.01]], 'rgba(255, 240, 186, 0.85)', 0.028);
    }

    // Contained metallic-gold thrust sheen & fine motion lines on STRIKE (strictly <= 1.79!)
    if (strike) {
      inkLine(ctx, [[collarX + 0.12, spearY - 0.11], [tipX, spearY]], sgL, 0.034);
      inkLine(ctx, [[collarX + 0.12, spearY + 0.11], [tipX, spearY]], sgM, 0.028);
      inkLine(ctx, [[1.14, spearY - 0.19], [1.76, spearY - 0.09]], 'rgba(255, 232, 160, 0.72)', 0.024);
      inkLine(ctx, [[1.18, spearY + 0.19], [1.74, spearY + 0.09]], 'rgba(242, 184, 65, 0.60)', 0.022);
    }
  }
}

function drawTowerShield(ctx, shieldDx, shieldDy, shieldRot, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...STEEL);
  const [srL, srM, srS] = flashRamp(flash, ...STEEL_RIM);
  const [irS] = flashRamp(flash, '#121d2e', '#101724', '#0b1019');
  const [gL, gM, gS] = flashRamp(flash, ...GOLD);

  ctx.save();
  ctx.translate(shieldDx, shieldDy);
  ctx.rotate(shieldRot);

  // 1. Outer beveled steel rim fill
  pathFillStroke(
    ctx,
    traceShield,
    makeLinearGrad(ctx, 0.02, -1.04, 1.02, 1.02, srL, srM, srS),
    null,
    0
  );

  // 2. Clipped interior — guarantees ZERO pixel leakage outside the shield silhouette
  ctx.save();
  ctx.beginPath();
  traceShield(ctx);
  ctx.clip();

  // Inner recessed shield plate — left sunlit facet
  poly(
    ctx,
    [[0.12, -0.68], [0.54, -0.92], [0.54, 0.88], [0.15, 0.58]],
    makeLinearGrad(ctx, 0.12, -0.90, 0.54, 0.86, flash ? '#ffffff' : '#7ea7c4', flash ? '#eef6ff' : '#4a6f92', flash ? '#dcecff' : '#2f4b6e'),
    null,
    0
  );
  // Inner recessed shield plate — right cool shadow facet
  poly(
    ctx,
    [[0.54, -0.92], [0.92, -0.68], [0.87, 0.41], [0.54, 0.88]],
    makeLinearGrad(ctx, 0.54, -0.90, 0.92, 0.86, flash ? '#eef6ff' : '#324d70', flash ? '#dcecff' : '#223652', flash ? '#c8e5ff' : '#131f33'),
    null,
    0
  );

  if (!flash) {
    // Inner bevel outline separating raised steel rim from recessed face
    ctx.beginPath();
    ctx.moveTo(0.12, -0.68);
    ctx.lineTo(0.54, -0.92);
    ctx.lineTo(0.92, -0.68);
    ctx.lineTo(0.87, 0.41);
    ctx.lineTo(0.54, 0.88);
    ctx.lineTo(0.15, 0.58);
    ctx.closePath();
    ctx.strokeStyle = INK_SOFT;
    ctx.lineWidth = 0.036;
    ctx.stroke();

    // Subtle specular sheen along top-left bevel
    inkLine(ctx, [[0.08, -0.71], [0.53, -0.98]], 'rgba(232, 245, 255, 0.65)', 0.028);

    // Two subtle battle notches/scratches on the cold steel plate
    inkLine(ctx, [[0.20, -0.34], [0.36, -0.24]], 'rgba(12, 16, 26, 0.65)', 0.024);
    inkLine(ctx, [[0.21, -0.315], [0.35, -0.22]], 'rgba(205, 228, 245, 0.38)', 0.014);
    inkLine(ctx, [[0.68, 0.36], [0.84, 0.25]], 'rgba(12, 16, 26, 0.6)', 0.024);
    inkLine(ctx, [[0.69, 0.382], [0.83, 0.275]], 'rgba(180, 208, 232, 0.3)', 0.014);

    // Subtle bottom trim chevrons
    inkLine(ctx, [[0.24, 0.46], [0.54, 0.72], [0.79, 0.38]], 'rgba(12, 16, 26, 0.42)', 0.022);
  }

  // Raised central aged-gold spine ridge
  shadedPoly(
    ctx,
    [[0.495, -0.94], [0.585, -0.94], [0.58, 0.90], [0.50, 0.90]],
    gL, gM, gS, INK, 0.034
  );

  // Embossed Gothic heraldic diamond emblem
  // Outer gold frame
  shadedPoly(
    ctx,
    [[0.54, -0.34], [0.78, -0.04], [0.54, 0.26], [0.30, -0.04]],
    gL, gM, gS, INK, 0.042
  );
  if (!flash) {
    // Upper-left bright bevel facet
    poly(ctx, [[0.54, -0.30], [0.54, -0.04], [0.34, -0.04]], 'rgba(255, 246, 200, 0.55)', null, 0);
    // Lower-right shaded facet
    poly(ctx, [[0.54, -0.04], [0.74, -0.04], [0.54, 0.22]], 'rgba(104, 66, 14, 0.48)', null, 0);
    // Central dark inset socket
    poly(ctx, [[0.54, -0.15], [0.63, -0.04], [0.54, 0.07], [0.45, -0.04]], irS, INK, 0.026);
    // Tiny cold-steel glint dot inside socket
    poly(ctx, [[0.52, -0.08], [0.55, -0.05], [0.52, -0.02], [0.49, -0.05]], '#b8d7eb', null, 0);

    // 6 symmetrically placed inked metal rivets along the beveled rim
    metalRivet(ctx, 0.13, -0.66, 0.032, srL);
    metalRivet(ctx, 0.91, -0.66, 0.032, srL);
    metalRivet(ctx, 0.09, -0.04, 0.032, srL);
    metalRivet(ctx, 0.92, -0.04, 0.032, srL);
    metalRivet(ctx, 0.16, 0.54, 0.032, srL);
    metalRivet(ctx, 0.85, 0.41, 0.032, srL);
  }

  ctx.restore();

  // 3. Crisp outer Gothic ink contour re-stroke (on top of clipped interior!)
  pathFillStroke(ctx, traceShield, null, INK, 0.066);

  ctx.restore();
}

export const animationFrequency = 0.12;

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const windup = !dead && e.combatState === 'WINDUP';
  const strike = !dead && e.combatState === 'STRIKE';

  const phase = dead ? 0 : fc * animationFrequency;
  const stride = dead ? 0 : Math.sin(phase);
  const bob = dead ? 0 : Math.abs(Math.cos(phase)) * 0.045;
  const sway = dead ? 0 : Math.sin(phase - 0.6) * 0.08;

  const bodyTilt = windup ? -0.09 : (strike ? 0.07 : 0);
  const bodyDx = windup ? -0.08 : (strike ? 0.06 : 0);
  const bodyDy = windup ? 0.05 : (strike ? 0.02 : -bob);

  const shieldDx = windup ? -0.08 : (strike ? 0.14 : 0);
  const shieldDy = windup ? 0.02 : (strike ? 0.0 : -bob * 0.5);
  const shieldRot = windup ? -0.06 : (strike ? 0.05 : 0);

  beginSkin(ctx, e);

  // Legs remain grounded in world Y
  drawTunicTail(ctx, sway, flash);
  drawLegs(ctx, stride, windup, strike, flash);

  // Upper armored body pivots subtly for weighty march / WINDUP brace / STRIKE lunge
  ctx.save();
  ctx.translate(bodyDx, bodyDy);
  ctx.rotate(bodyTilt);
  drawTorsoAndPauldron(ctx, flash);
  drawHelmAndGorget(ctx, windup, strike, flash);
  ctx.restore();

  // Full-length spear behind the tower shield
  drawSpear(ctx, windup, strike, bob, flash);

  // Dominant Gothic tower shield in foreground
  drawTowerShield(ctx, shieldDx, shieldDy, shieldRot, flash);

  endSkin(ctx);
}
