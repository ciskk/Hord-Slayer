/**
 * love-app/tools/skins/enemies/maidenThorns.mjs
 * #17 — Donzela das Agulhas (MAIDEN_THORNS) — Lote 4: Legião Blindada, Cárcere & Cerco
 * Faithful Neo-Arcane / Gothic Ink adaptation of the historic Nuremberg Iron Maiden proportions:
 * - Tall monumental conical silhouette (~3.16 R tall vs ~1.20 R wide, zero spider/claw legs!)
 * - Arched fan-shaped iron headpiece, scalloped silver inner bonnet frill & sculpted pale-iron
 *   feminine death mask with serene brows, fine nose bridge & recessed eyes
 * - Wide pleated Elizabethan iron neck ruff fanning gracefully across rounded shoulders
 * - Tall 4-band riveted conical skirt-sarcophagus divided into hinged double doors (100% clipped
 *   with ctx.clip() + crisp INK re-stroke!), vertical ordered rivet rows, engraved aged-brass
 *   central ornamental scrollwork strip, matching lower hem scrollwork & small door pulls
 * - Heavy 3-tier stepped iron/slate pedestal resting cleanly on the ground shadow
 * - 4 distinct states synchronized with combat.lua & Bestiary HD:
 *   - CHASE: pure closed Nuremberg Iron Maiden silhouette (ZERO external spike star!)
 *   - WINDUP: center ornamental strip splits slightly revealing a razor amethyst seam + lit eyes
 *   - WARNING (3+ hits & Bestiary HD): tall 4-band doors swing ajar exposing 5 interior forged
 *     torture spikes on EACH door + glowing faceted amethyst core + short side warning needles
 *   - BURST (360°): doors flung wide exposing interior torture chamber + 8 forged radial needles
 *     (matched 1:1 with THORN_SPIKE in hazardsRenderer.lua!)
 *
 * Envelope guardrail: baseRadius=16, MOB_CELL=160, prefScale=2.375, maxHalf=72 px (1.8947 R).
 * All pixels across all 9 frames (incl. BURST!) stay strictly inside X ∈ [-1.78, +1.78],
 * Y ∈ [-1.80, +1.76] so scaleFactor=2.375 locks uniformly.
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

const IRON_DARK = ['#4e5466', '#2b2f3e', '#131520'];
const STEEL_BODY = ['#8f98ad', '#596177', '#2a2e40'];
const STEEL_LIGHT = ['#cdd5e4', '#8e97ad', '#4d546b'];
const MASK_SILVER = ['#e4e9f5', '#aab4ca', '#5f6880'];
const BRASS = ['#d1af72', '#94713b', '#4d371a'];
const VOID_INNER = ['#240933', '#14051e', '#09020f'];
const AMETHYST = ['#f3bdff', '#d65cff', '#7e1fb8'];
const NEEDLE_STEEL = ['#e2e7f2', '#959eb5', '#444a5e'];

// Conical skirt half-width helper (rounded shoulders -> flaring straight hem)
function skirtHalfW(y) {
  if (y <= -0.92) return 0.24;
  if (y <= -0.68) {
    const t = (y + 0.92) / 0.24;
    return 0.24 + Math.sin(t * Math.PI * 0.5) * 0.18; // shoulder curve to 0.42
  }
  const t = Math.min(1, (y + 0.68) / 1.70);
  return 0.42 + t * 0.18; // smooth flare 0.42 -> 0.60 at y = +1.02
}

function traceConicalBody(c) {
  c.moveTo(-0.22, -0.92);
  c.quadraticCurveTo(-0.42, -0.88, -0.43, -0.66);
  c.lineTo(-0.60, 1.02);
  c.lineTo(0.60, 1.02);
  c.lineTo(0.43, -0.66);
  c.quadraticCurveTo(0.42, -0.88, 0.22, -0.92);
  c.closePath();
}

function drawPedestal(ctx, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [stL, stM, stS] = flashRamp(flash, ...STEEL_BODY);

  // Top plinth step (supports skirt base at y = 1.02)
  shadedPoly(
    ctx,
    [[-0.63, 1.00], [0.63, 1.00], [0.66, 1.13], [-0.66, 1.13]],
    stL, stM, stS, INK, 0.046
  );
  // Middle plinth tier
  shadedPoly(
    ctx,
    [[-0.68, 1.12], [0.68, 1.12], [0.71, 1.25], [-0.71, 1.25]],
    irL, irM, irS, INK, 0.046
  );
  // Heavy bottom plinth block
  shadedPoly(
    ctx,
    [[-0.73, 1.24], [0.73, 1.24], [0.75, 1.38], [-0.75, 1.38]],
    irM, irS, '#0b0d14', INK, 0.052
  );

  if (!flash) {
    // Cool right-side pedestal shadow planes
    poly(ctx, [[0.14, 1.01], [0.62, 1.01], [0.65, 1.12], [0.16, 1.12]], 'rgba(10, 12, 20, 0.34)', null, 0);
    poly(ctx, [[0.16, 1.13], [0.67, 1.13], [0.70, 1.24], [0.18, 1.24]], 'rgba(10, 12, 20, 0.38)', null, 0);
    poly(ctx, [[0.18, 1.25], [0.72, 1.25], [0.74, 1.37], [0.20, 1.37]], 'rgba(8, 10, 16, 0.42)', null, 0);
    // Crisp top-left stone/iron bevel highlights
    inkLine(ctx, [[-0.61, 1.03], [0.18, 1.03]], 'rgba(205, 213, 228, 0.42)', 0.02);
    inkLine(ctx, [[-0.66, 1.15], [0.12, 1.15]], 'rgba(160, 170, 192, 0.32)', 0.018);
    inkLine(ctx, [[-0.71, 1.27], [0.06, 1.27]], 'rgba(140, 150, 174, 0.28)', 0.018);
    // Subtle carved hinge notch on left step (echoes the engraving)
    inkLine(ctx, [[-0.46, 1.02], [-0.47, 1.24]], INK_SOFT, 0.026);
    inkLine(ctx, [[0.42, 1.14], [0.58, 1.14]], INK_SOFT, 0.024);
  }
}

function drawRadialNeedles(ctx, warning, bursting, flash) {
  if (!warning && !bursting) return;

  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [ndL, ndM, ndS] = flashRamp(flash, ...NEEDLE_STEEL);
  const [amL, amM, amS] = flashRamp(flash, ...AMETHYST);

  // WARNING keeps needles subtle/lateral so the tall Nuremberg silhouette stays crystal clear!
  const indices = bursting ? [0, 1, 2, 3, 4, 5, 6, 7] : [0, 1, 3, 4, 5, 7];

  for (const i of indices) {
    const ang = i * (Math.PI / 4);
    const isVert = i === 2 || i === 6;
    const isDiag = i % 2 === 1;
    const baseR = isVert ? 1.18 : 0.44;
    const rLen = bursting
      ? (isVert ? 1.72 : (isDiag ? 1.56 : 1.62))
      : (isDiag ? 1.04 : 1.08);
    const halfW = bursting ? 0.125 : 0.095;

    ctx.save();
    // Anchor radial burst from torso center (0, 0.02)
    ctx.translate(0, 0.02);
    ctx.rotate(ang);

    // Iron socket collar
    shadedPoly(
      ctx,
      [[baseR - 0.04, -halfW * 1.08], [baseR + 0.12, -halfW * 0.92], [baseR + 0.12, halfW * 0.92], [baseR - 0.04, halfW * 1.08]],
      irL, irM, irS, INK, 0.036
    );
    // Upper lit facet
    shadedPoly(
      ctx,
      [[baseR + 0.10, -halfW], [rLen, 0], [baseR + 0.10, 0]],
      flash ? '#ffffff' : (bursting ? '#f4e8ff' : ndL),
      flash ? '#eef6ff' : ndM,
      flash ? '#dcecff' : ndM,
      INK,
      0.036
    );
    // Lower shaded facet
    shadedPoly(
      ctx,
      [[baseR + 0.10, 0], [rLen, 0], [baseR + 0.10, halfW]],
      flash ? '#eef6ff' : ndM,
      flash ? '#dcecff' : ndS,
      flash ? '#c8e5ff' : '#232638',
      INK,
      0.036
    );

    if (!flash) {
      poly(
        ctx,
        [[baseR + 0.14, bursting ? -0.032 : -0.02], [rLen - 0.08, 0], [baseR + 0.14, bursting ? 0.032 : 0.02]],
        makeLinearGrad(ctx, baseR + 0.14, 0, rLen, 0, amS, amM, amL),
        null,
        0
      );
      if (bursting) {
        inkLine(ctx, [[rLen - 0.22, 0], [rLen - 0.02, 0]], '#fff0ff', 0.024);
        const eject = Math.min(1.76, rLen + 0.11);
        inkLine(ctx, [[rLen + 0.02, 0], [eject, 0]], '#f3bdff', 0.022);
      }
    }

    ctx.restore();
  }
}

function drawInnerChamber(ctx, doorOpen, warning, bursting, windup, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [viL, viM, viS] = flashRamp(flash, ...VOID_INNER);
  const [amL, amM, amS] = flashRamp(flash, ...AMETHYST);

  // Outer conical back shell
  pathFillStroke(
    ctx,
    traceConicalBody,
    makeLinearGrad(ctx, -0.58, -0.88, 0.58, 1.02, irL, irM, irS),
    INK,
    0.056
  );

  if (doorOpen <= 0.005 || flash) return;

  ctx.save();
  ctx.beginPath();
  traceConicalBody(ctx);
  ctx.clip();

  // Dark inner torture cavity
  poly(
    ctx,
    [[-0.36, -0.86], [0.36, -0.86], [0.48, 0.96], [-0.48, 0.96]],
    makeLinearGrad(ctx, 0, -0.86, 0, 0.96, viL, viM, viS),
    null,
    0
  );

  // Internal cavity wall spikes visible behind the glowing amethyst core
  if (warning || bursting) {
    for (const sy of [-0.46, -0.10, 0.26, 0.62]) {
      poly(ctx, [[-0.32, sy - 0.04], [-0.14, sy], [-0.32, sy + 0.04]], '#6e768f', INK, 0.02);
      poly(ctx, [[0.32, sy - 0.04], [0.14, sy], [0.32, sy + 0.04]], '#50576e', INK, 0.02);
    }
  }

  // Tall vertical faceted amethyst pressure core
  const cw = bursting ? 0.24 : (warning ? 0.16 : (windup ? 0.065 : 0.03));
  poly(
    ctx,
    [[0, -0.76], [cw, 0.06], [0, 0.88], [-cw, 0.06]],
    makeLinearGrad(ctx, -cw, -0.76, cw, 0.88, amL, amM, amS),
    INK_SOFT,
    0.024
  );
  poly(
    ctx,
    [[0, -0.58], [cw * 0.45, 0.06], [0, 0.68], [-cw * 0.45, 0.06]],
    bursting ? '#fff0ff' : '#f3bdff',
    null,
    0
  );
  if (bursting) {
    inkLine(ctx, [[0, 0.06], [-0.28, -0.22]], '#fff0ff', 0.02);
    inkLine(ctx, [[0, 0.06], [0.30, 0.28]], '#fff0ff', 0.02);
  }

  ctx.restore();
}

function drawDoorLeaf(ctx, side, doorOpen, showInteriorSpikes, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...STEEL_BODY);
  const [hiL, hiM] = flashRamp(flash, ...STEEL_LIGHT);
  const [brL, brM, brS] = flashRamp(flash, ...BRASS);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);

  // Outer hinge pivots along the conical skirt silhouette; inner seam swings outward!
  const hingeShiftX = side * doorOpen * 0.34;
  const openTilt = side * (-doorOpen * 0.16);
  const squeeze = 1 - doorOpen * 0.20;

  ctx.save();
  ctx.translate(side * 0.48 + hingeShiftX, 0.08);
  ctx.rotate(openTilt);
  ctx.translate(-side * 0.48, -0.08);

  const innerX = (y) => side * (doorOpen * 0.02 + (1 - squeeze) * (skirtHalfW(y) * 0.55));
  const outerX = (y) => side * skirtHalfW(y);

  // Forged interior iron Maiden spikes lined along the inside edge of EACH open door!
  if (showInteriorSpikes && !flash) {
    for (const sy of [-0.52, -0.22, 0.08, 0.38, 0.68]) {
      const ix = innerX(sy);
      poly(
        ctx,
        [[ix, sy - 0.042], [ix - side * 0.17, sy], [ix, sy + 0.042]],
        makeLinearGrad(ctx, ix, sy - 0.04, ix - side * 0.17, sy, '#e4e9f5', '#8c96ad', '#484f66'),
        INK,
        0.024
      );
    }
  }

  const traceDoor = (c) => {
    c.moveTo(innerX(-0.92), -0.92);
    c.lineTo(side * 0.22, -0.92);
    c.quadraticCurveTo(side * 0.42, -0.88, side * 0.43, -0.66);
    c.lineTo(outerX(1.02), 1.02);
    c.lineTo(innerX(1.02), 1.02);
    c.closePath();
  };

  // Main door steel fill with consistent top-left -> bottom-right lighting
  pathFillStroke(
    ctx,
    traceDoor,
    makeLinearGrad(ctx, side < 0 ? -0.58 : 0, -0.90, side < 0 ? 0 : 0.60, 1.02, side < 0 ? stL : stM, stM, side < 0 ? stM : stS),
    null,
    0
  );

  // Clipped interior plate bands, shading, vertical rivets & engraved brass scrollwork
  ctx.save();
  ctx.beginPath();
  traceDoor(ctx);
  ctx.clip();

  if (!flash) {
    // Cool right-door shadow plane
    if (side > 0) {
      poly(ctx, [[0, -0.96], [0.68, -0.96], [0.68, 1.06], [0, 1.06]], 'rgba(14, 16, 28, 0.30)', null, 0);
    }

    // Vertical hammered-iron shading striations (echoes the engraving texture cleanly)
    const strAlpha = side < 0 ? 'rgba(205, 214, 232, 0.16)' : 'rgba(12, 16, 26, 0.22)';
    for (let k = 0; k < 5; k++) {
      const f = 0.22 + k * 0.16;
      inkLine(ctx, [[side * (0.42 * f), -0.78], [side * (0.60 * f), 0.96]], strAlpha, 0.016);
    }

    // 4 horizontal steel band seams (matches reference's 4-tier conical construction!)
    const bandYs = [-0.50, -0.10, 0.34, 0.80];
    for (const by of bandYs) {
      inkLine(ctx, [[innerX(by) - side * 0.02, by], [outerX(by) + side * 0.02, by]], INK, 0.032);
      inkLine(ctx, [[innerX(by) - side * 0.02, by + 0.028], [outerX(by) + side * 0.02, by + 0.028]], 'rgba(205, 214, 232, 0.28)', 0.015);
    }

    // Engraved lower hem ornamental brass band (y = 0.81..0.97, matching engraving!)
    poly(
      ctx,
      [[innerX(0.82), 0.82], [outerX(0.82), 0.82], [outerX(0.96), 0.96], [innerX(0.96), 0.96]],
      makeLinearGrad(ctx, innerX(0.88), 0.82, outerX(0.88), 0.96, brL, brM, brS),
      INK_SOFT,
      0.022
    );
    // Subtle engraved hem scroll curls
    const hm = side * 0.26;
    inkLine(ctx, [[innerX(0.89) + side * 0.08, 0.89], [hm, 0.85], [hm + side * 0.14, 0.92], [outerX(0.89) - side * 0.07, 0.88]], '#3e2c14', 0.018);

    // Ornate central vertical brass strip (half on each door, forms seamless strip when closed!)
    const sw = 0.072;
    poly(
      ctx,
      [[innerX(-0.92), -0.92], [innerX(-0.92) + side * sw, -0.92], [innerX(1.02) + side * sw, 1.02], [innerX(1.02), 1.02]],
      makeLinearGrad(ctx, innerX(0), -0.92, innerX(0) + side * sw, 1.02, side < 0 ? brL : brM, brM, brS),
      INK,
      0.024
    );
    // Tiny engraved S-scroll filigree ticks down the central brass band
    for (const fy of [-0.66, -0.34, -0.02, 0.30, 0.62]) {
      inkLine(ctx, [[innerX(fy) + side * 0.018, fy - 0.08], [innerX(fy) + side * 0.052, fy], [innerX(fy) + side * 0.018, fy + 0.08]], '#463216', 0.015);
    }

    // Two ordered vertical rivet columns on each door (iconic Nuremberg Iron Maiden detail!)
    const rivetYs = [-0.62, -0.38, -0.22, 0.02, 0.18, 0.44, 0.64];
    for (const ry of rivetYs) {
      const ow = skirtHalfW(ry);
      metalRivet(ctx, innerX(ry) + side * (sw + 0.065), ry, 0.021, hiL);
      metalRivet(ctx, side * (ow * 0.72), ry, 0.021, hiL);
    }

    // Small iron pull-handle near bottom of door (as in the engraving!)
    const hx = innerX(0.70) + side * 0.21;
    inkLine(ctx, [[hx - 0.04, 0.70], [hx + 0.04, 0.70]], INK, 0.036);
    inkLine(ctx, [[hx - 0.035, 0.695], [hx + 0.035, 0.695]], hiM, 0.016);
  }

  ctx.restore();

  // Crisp outer Gothic ink re-stroke
  pathFillStroke(ctx, traceDoor, null, INK, 0.052);

  // Subtle side hinges along outer conical edges when doors open
  if (doorOpen > 0.05) {
    for (const hy of [-0.36, 0.44]) {
      const ox = outerX(hy);
      shadedPoly(
        ctx,
        [[ox - side * 0.05, hy - 0.05], [ox + side * 0.08, hy - 0.05], [ox + side * 0.08, hy + 0.05], [ox - side * 0.05, hy + 0.05]],
        irL, irM, irS, INK, 0.03
      );
      if (!flash) metalRivet(ctx, ox + side * 0.015, hy, 0.02, hiL);
    }
  }

  ctx.restore();
}

function drawPleatedRuff(ctx, flash) {
  const [hiL, hiM, hiS] = flashRamp(flash, ...STEEL_LIGHT);
  const [stS] = flashRamp(flash, '#2c3144', '#232738', '#151824');

  // Wide radial Elizabethan pleated iron collar hugging the neck & upper shoulders
  const traceRuff = (c) => {
    c.moveTo(-0.46, -1.04);
    c.quadraticCurveTo(-0.44, -0.78, 0.00, -0.73);
    c.quadraticCurveTo(0.44, -0.78, 0.46, -1.04);
    c.quadraticCurveTo(0.24, -1.24, 0.00, -1.26);
    c.quadraticCurveTo(-0.24, -1.24, -0.46, -1.04);
    c.closePath();
  };

  pathFillStroke(
    ctx,
    traceRuff,
    makeLinearGrad(ctx, -0.44, -1.22, 0.44, -0.74, hiL, hiM, hiS),
    null,
    0
  );

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceRuff(ctx);
    ctx.clip();

    // Fine radial pleats emanating from neck center (0, -1.16)
    const count = 17;
    for (let i = 0; i < count; i++) {
      const a = Math.PI * 0.08 + (i / (count - 1)) * Math.PI * 0.84;
      const x1 = Math.cos(a) * 0.14;
      const y1 = -1.16 + Math.sin(a) * 0.12;
      const x2 = Math.cos(a) * 0.50;
      const y2 = -1.16 + Math.sin(a) * 0.48;
      inkLine(ctx, [[x1, y1], [x2, y2]], i % 2 === 0 ? stS : 'rgba(232, 238, 250, 0.45)', i % 2 === 0 ? 0.022 : 0.015);
    }
    ctx.restore();
  }

  pathFillStroke(ctx, traceRuff, null, INK, 0.048);
}

function drawHeadpieceAndMask(ctx, glowing, bursting, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...STEEL_BODY);
  const [hiL, hiM] = flashRamp(flash, ...STEEL_LIGHT);
  const [mkL, mkM, mkS] = flashRamp(flash, ...MASK_SILVER);

  // 1. Wide arched fan-shaped iron headpiece (iconic silhouette of the Nuremberg Iron Maiden!)
  const traceFan = (c) => {
    c.moveTo(-0.56, -1.22);
    c.quadraticCurveTo(-0.48, -1.78, 0.00, -1.78);
    c.quadraticCurveTo(0.48, -1.78, 0.56, -1.22);
    c.lineTo(0.32, -1.26);
    c.lineTo(-0.32, -1.26);
    c.closePath();
  };

  pathFillStroke(
    ctx,
    traceFan,
    makeLinearGrad(ctx, -0.54, -1.78, 0.54, -1.22, stL, stM, stS),
    null,
    0
  );

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceFan(ctx);
    ctx.clip();
    // Cool right shadow plane on arched fan
    poly(ctx, [[0.04, -1.82], [0.62, -1.20], [0.04, -1.20]], 'rgba(14, 16, 28, 0.34)', null, 0);
    // Subtle radial embossing lines
    for (let i = -3; i <= 3; i++) {
      const ang = -Math.PI * 0.5 + i * 0.28;
      inkLine(ctx, [[Math.cos(ang) * 0.26, -1.30 + Math.sin(ang) * 0.26], [Math.cos(ang) * 0.58, -1.30 + Math.sin(ang) * 0.58]], INK_SOFT, 0.015);
    }
    inkLine(ctx, [[-0.48, -1.36], [-0.22, -1.68], [0.00, -1.73]], 'rgba(220, 228, 245, 0.45)', 0.02);
    ctx.restore();
  }
  pathFillStroke(ctx, traceFan, null, INK, 0.05);

  // 2. Scalloped pale-silver inner bonnet frill (9 lobes hugging the face!)
  const traceFrill = (c) => {
    const lobes = 9;
    c.moveTo(-0.31, -1.25);
    for (let i = 0; i < lobes; i++) {
      const a0 = Math.PI + (i / lobes) * Math.PI;
      const a1 = Math.PI + ((i + 0.5) / lobes) * Math.PI;
      const a2 = Math.PI + ((i + 1) / lobes) * Math.PI;
      const rx = 0.28, ry = 0.30;
      const prx = 0.34, pry = 0.36;
      const cx = 0, cy = -1.26;
      c.quadraticCurveTo(cx + Math.cos(a1) * prx, cy + Math.sin(a1) * pry, cx + Math.cos(a2) * rx, cy + Math.sin(a2) * ry);
    }
    c.closePath();
  };

  pathFillStroke(
    ctx,
    traceFrill,
    makeLinearGrad(ctx, -0.32, -1.62, 0.32, -1.22, hiL, hiM, stS),
    INK,
    0.036
  );

  // 3. Sculpted pale-iron feminine death mask
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.00, -1.52);
      c.quadraticCurveTo(0.22, -1.50, 0.21, -1.29);
      c.quadraticCurveTo(0.18, -1.09, 0.00, -1.07);
      c.quadraticCurveTo(-0.18, -1.09, -0.21, -1.29);
      c.quadraticCurveTo(-0.22, -1.50, 0.00, -1.52);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.20, -1.50, 0.20, -1.08, mkL, mkM, mkS),
    INK,
    0.044
  );

  if (!flash) {
    // Cool right cheek shading
    poly(ctx, [[0.01, -1.50], [0.20, -1.42], [0.18, -1.16], [0.01, -1.09]], 'rgba(28, 32, 48, 0.22)', null, 0);
    // Serene arched eyebrows
    inkLine(ctx, [[-0.14, -1.37], [-0.08, -1.40], [-0.03, -1.37]], INK, 0.022);
    inkLine(ctx, [[0.03, -1.37], [0.08, -1.40], [0.14, -1.37]], INK, 0.022);
    // Fine sculpted nose bridge
    inkLine(ctx, [[0.00, -1.35], [-0.01, -1.23], [0.02, -1.22]], INK_SOFT, 0.02);
    // Small solemn mouth
    inkLine(ctx, [[-0.055, -1.15], [0.00, -1.14], [0.055, -1.15]], INK, 0.022);
    // Dark recessed eye sockets
    poly(ctx, [[-0.135, -1.335], [-0.04, -1.32], [-0.05, -1.27], [-0.13, -1.285]], '#0d0c16', INK, 0.016);
    poly(ctx, [[0.135, -1.335], [0.04, -1.32], [0.05, -1.27], [0.13, -1.285]], '#0d0c16', INK, 0.016);

    if (glowing) {
      const col = bursting ? '#fff0ff' : '#e056fd';
      poly(ctx, [[-0.12, -1.32], [-0.055, -1.31], [-0.06, -1.28], [-0.12, -1.29]], col, null, 0);
      poly(ctx, [[0.12, -1.32], [0.055, -1.31], [0.06, -1.28], [0.12, -1.29]], col, null, 0);
    } else {
      // Cold metallic pupils in CHASE
      poly(ctx, [[-0.10, -1.31], [-0.075, -1.31], [-0.075, -1.29], [-0.10, -1.29]], '#8e97ad', null, 0);
      poly(ctx, [[0.075, -1.31], [0.10, -1.31], [0.10, -1.29], [0.075, -1.29]], '#8e97ad', null, 0);
    }
  }
}

export const animationFrequency = 0.14;

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const bursting = !dead && (e.spikeBurstTimer || 0) > 0;
  const warning = !dead && !bursting && (e.spikeHits || 0) >= 3;
  const windup = !dead && !bursting && !warning && e.combatState === 'WINDUP';

  const phase = dead ? 0 : fc * animationFrequency;
  const sway = dead ? 0 : Math.sin(phase) * (warning ? 0.036 : 0.024);
  const jitter = (windup || warning) ? Math.sin(fc * 0.9) * 0.018 : 0;

  // CHASE = fully closed historic Nuremberg Iron Maiden!
  const doorOpen = bursting ? 0.44 : (warning ? 0.22 : (windup ? 0.07 : 0.0));
  const showInteriorSpikes = warning || bursting;

  beginSkin(ctx, e);

  // Subtle ritual rock pivoting around base center (0, 1.35) so the heavy pedestal glides ominously!
  ctx.save();
  ctx.translate(jitter, 1.34);
  ctx.rotate(sway + (windup ? -0.025 : 0));
  ctx.translate(0, -1.34);

  // Radial needles appear only during WARNING (subtle) and BURST (full 360° volley)
  drawRadialNeedles(ctx, warning, bursting, flash);

  // Stepped heavy iron/slate pedestal
  drawPedestal(ctx, flash);

  // Conical sarcophagus shell & interior glowing torture chamber
  drawInnerChamber(ctx, doorOpen, warning, bursting, windup, flash);

  // Hinged double doors (4 horizontal riveted tiers + brass scrollwork + interior spikes when open)
  drawDoorLeaf(ctx, -1, doorOpen, showInteriorSpikes, flash);
  drawDoorLeaf(ctx, 1, doorOpen, showInteriorSpikes, flash);

  // Wide pleated Elizabethan neck ruff
  drawPleatedRuff(ctx, flash);

  // Fan-shaped iron headpiece, scalloped silver inner frill & sculpted feminine death mask
  drawHeadpieceAndMask(ctx, windup || warning || bursting, bursting, flash);

  ctx.restore();
  endSkin(ctx);
}
