/**
 * love-app/tools/skins/enemies/chainFlayer.mjs
 * #16 — Flagelador de Correntes (CHAIN_FLAYER) — Lote 4: Legião Blindada, Cárcere & Cerco
 * Neo-Arcane / Gothic Ink overhaul (3/4 executioner facing +X):
 * - Heavy iron-shod leather boots & wide scarred executioner torso beneath a stitched,
 *   blood-stained dark crimson butcher's apron (clipped with ctx.clip() + INK re-stroke!)
 * - Asymmetric spiked black-iron left pauldron wrapped with prison chain coils & shackle rings
 * - Riveted iron collar & pointed Gothic crimson executioner hood with recessed eye slits
 *   that glow contained crimson-amber during WINDUP and THROW
 * - Articulated oval black-iron chain links + forged cold-steel barbed prison hook
 *   matching the unified live CHAIN_HOOK projectile in hazardsRenderer.lua 1:1
 * - Distinct poses:
 *   - CHASE: heavy stride, hanging catenary chain + barbed hook swaying naturally
 *   - WINDUP: braced lean back, arm raised coiling taut chain + barbed hook poised (fixes legacy bug!)
 *   - THROW: lunging forward with outstretched shackled gauntlet EXACTLY at (0.68, -0.02)
 *            and NO hanging chain/hook, so the live CHAIN_HOOK connects seamlessly to the hand!
 *
 * Envelope guardrail: baseRadius=16, MOB_CELL=160, prefScale=2.375, maxHalf=72 px (1.8947 u).
 * All pixels across all 8 frames stay strictly inside X ∈ [-1.45, +1.78], Y ∈ [-1.40, +1.20]
 * so scaleFactor=2.375 locks uniformly across CHASE:0..5, WINDUP & THROW.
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
  taperedLimb,
  inkLine,
  makeLinearGrad,
  metalRivet,
  flashRamp,
} from '../skinStyle.mjs';

export const THROW_HAND_ANCHOR = { x: 0.68, y: -0.02 };

const SKIN = ['#c9a992', '#9c7862', '#5c4135'];
const HOOD = ['#8e2d35', '#5c1820', '#2b090f'];
const APRON = ['#70252b', '#46151a', '#21080b'];
const LEATHER = ['#4e3b35', '#2c201e', '#140e0e'];
const IRON = ['#5e6d7e', '#35404e', '#171d26'];
const IRON_RIM = ['#a6b7c9', '#5a6a7d', '#242d38'];
const STEEL_HOOK = ['#d5e1eb', '#8c9eb0', '#3e4c5c'];
const BLOOD_TIP = ['#9e2632', '#6b141e', '#36080d'];

function traceApron(c, sway) {
  c.moveTo(-0.38, -0.24);
  c.lineTo(0.28, -0.24);
  c.lineTo(0.42 + sway * 0.25, 0.72);
  c.lineTo(0.18 + sway * 0.25, 0.66);
  c.lineTo(0.02 + sway * 0.2, 0.84);
  c.lineTo(-0.18 + sway * 0.25, 0.70);
  c.lineTo(-0.46 + sway * 0.3, 0.80);
  c.closePath();
}

function drawChainLink(ctx, x, y, angle, broad, flash) {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);
  const rx = broad ? 0.145 : 0.135;
  const ry = broad ? 0.088 : 0.044;

  // Outer ink contour
  ctx.beginPath();
  ctx.ellipse(0, 0, rx, ry, 0, 0, Math.PI * 2);
  ctx.strokeStyle = flash ? '#ffffff' : INK;
  ctx.lineWidth = broad ? 0.086 : 0.074;
  ctx.stroke();

  // Iron link body
  ctx.beginPath();
  ctx.ellipse(0, 0, rx, ry, 0, 0, Math.PI * 2);
  ctx.strokeStyle = flash ? '#eef6ff' : '#4a5868';
  ctx.lineWidth = broad ? 0.046 : 0.038;
  ctx.stroke();

  // Top-left cold iron specular highlight
  if (!flash) {
    ctx.beginPath();
    ctx.ellipse(-rx * 0.08, -ry * 0.28, rx * 0.68, Math.max(0.014, ry * 0.52), 0, Math.PI * 1.05, Math.PI * 1.92);
    ctx.strokeStyle = '#a6b7c9';
    ctx.lineWidth = 0.022;
    ctx.stroke();
  }
  ctx.restore();
}

/**
 * Shared barbed prison hook geometry (replicated 1:1 in love-app/src/render/hazardsRenderer.lua!).
 * Anchor (0, 0) is the rear shackle eye where the last chain link attaches; hook curves forward (+X).
 */
function drawBarbedHook(ctx, x, y, angle, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON);
  const [stL, stM, stS] = flashRamp(flash, ...STEEL_HOOK);
  const [blL, blM, blS] = flashRamp(flash, ...BLOOD_TIP);

  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);

  // Rear iron collar/shackle cuff
  shadedPoly(
    ctx,
    [[-0.08, -0.09], [0.09, -0.09], [0.09, 0.09], [-0.08, 0.09]],
    irL, irM, irS, INK, 0.044
  );
  if (!flash) {
    metalRivet(ctx, 0.005, 0.0, 0.026, '#a6b7c9');
  }

  // Curved barbed hook body (same silhouette as live CHAIN_HOOK!)
  const traceHook = (c) => {
    c.moveTo(0.08, -0.075);
    c.lineTo(0.28, -0.085);
    c.quadraticCurveTo(0.49, -0.06, 0.50, 0.14);
    c.quadraticCurveTo(0.47, 0.34, 0.18, 0.36);
    c.lineTo(0.08, 0.24);
    c.lineTo(0.22, 0.22);
    c.quadraticCurveTo(0.35, 0.21, 0.35, 0.10);
    c.quadraticCurveTo(0.34, 0.02, 0.08, 0.045);
    c.closePath();
  };

  pathFillStroke(
    ctx,
    traceHook,
    makeLinearGrad(ctx, 0.08, -0.08, 0.48, 0.36, stL, stM, stS),
    null,
    0
  );

  // Clip dried blood tip & bevel specular cleanly inside the hook contour
  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceHook(ctx);
    ctx.clip();

    // Dried blood stain near the barbed tip
    poly(
      ctx,
      [[0.06, 0.19], [0.30, 0.19], [0.34, 0.38], [0.05, 0.38]],
      makeLinearGrad(ctx, 0.10, 0.20, 0.30, 0.36, blL, blM, blS),
      null,
      0
    );
    // Crisp top-edge steel glint
    inkLine(ctx, [[0.10, -0.048], [0.30, -0.052], [0.43, 0.02]], 'rgba(240, 248, 255, 0.72)', 0.024);
    ctx.restore();
  }

  // Final crisp Gothic ink re-stroke
  pathFillStroke(ctx, traceHook, null, INK, 0.048);

  // Sharp inner barb spike protruding downward-left
  shadedPoly(
    ctx,
    [[0.22, 0.22], [0.18, 0.36], [0.02, 0.27]],
    flash ? '#ffffff' : blL,
    flash ? '#eef6ff' : stM,
    flash ? '#c8e5ff' : blS,
    INK,
    0.036
  );

  ctx.restore();
}

function drawLegs(ctx, stride, windup, throwing, flash) {
  const [leL, leM, leS] = flashRamp(flash, ...LEATHER);
  const [irL, irM, irS] = flashRamp(flash, ...IRON);

  const bx = windup ? -0.34 : (throwing ? -0.44 : (-0.28 - stride * 0.14));
  const fx = windup ? 0.16 : (throwing ? 0.26 : (0.14 + stride * 0.14));
  const bLift = (windup || throwing) ? 0 : Math.max(0, -stride) * 0.045;
  const fLift = (windup || throwing) ? 0 : Math.max(0, stride) * 0.045;

  // Rear boot (darker)
  shadedPoly(
    ctx,
    [[bx - 0.15, 0.56 - bLift * 0.5], [bx + 0.12, 0.56 - bLift * 0.5], [bx + 0.10, 0.90 - bLift], [bx - 0.17, 0.90 - bLift]],
    leM, leS, '#0a0707', INK, 0.05
  );
  shadedPoly(
    ctx,
    [[bx - 0.19, 0.87 - bLift], [bx + 0.13, 0.87 - bLift], [bx + 0.23, 0.99 - bLift], [bx - 0.20, 1.00 - bLift]],
    irM, irS, '#0b0e14', INK, 0.05
  );

  // Front boot with iron toe-cap
  shadedPoly(
    ctx,
    [[fx - 0.14, 0.56 - fLift * 0.5], [fx + 0.14, 0.56 - fLift * 0.5], [fx + 0.12, 0.90 - fLift], [fx - 0.16, 0.90 - fLift]],
    leL, leM, leS, INK, 0.052
  );
  shadedPoly(
    ctx,
    [[fx - 0.17, 0.87 - fLift], [fx + 0.16, 0.87 - fLift], [fx + 0.29, 1.00 - fLift], [fx - 0.18, 1.02 - fLift]],
    irL, irM, irS, INK, 0.052
  );
  if (!flash) {
    inkLine(ctx, [[fx - 0.06, 0.64 - fLift * 0.5], [fx - 0.08, 0.83 - fLift]], 'rgba(180, 160, 150, 0.26)', 0.022);
    inkLine(ctx, [[fx + 0.04, 0.90 - fLift], [fx + 0.22, 0.97 - fLift]], 'rgba(166, 183, 201, 0.38)', 0.02);
  }
}

function drawTorsoAndApron(ctx, sway, flash) {
  const [skL, skM, skS] = flashRamp(flash, ...SKIN);
  const [apL, apM, apS] = flashRamp(flash, ...APRON);
  const [leL, leM, leS] = flashRamp(flash, ...LEATHER);
  const [irL, irM, irS] = flashRamp(flash, ...IRON);
  const [blL, blM, blS] = flashRamp(flash, ...BLOOD_TIP);

  // Broad muscular scarred torso / upper shoulders
  shadedPoly(
    ctx,
    [[-0.72, -0.34], [-0.40, -0.60], [0.28, -0.54], [0.54, -0.26], [0.42, 0.24], [-0.56, 0.26]],
    skL, skM, skS, INK, 0.062
  );
  if (!flash) {
    // Cool right shoulder shadow plane
    poly(ctx, [[0.14, -0.52], [0.28, -0.53], [0.52, -0.26], [0.40, 0.22], [0.16, 0.20]], 'rgba(30, 16, 16, 0.30)', null, 0);
    // Faint scars on right chest/shoulder
    inkLine(ctx, [[0.18, -0.38], [0.34, -0.28]], 'rgba(92, 42, 42, 0.55)', 0.022);
    inkLine(ctx, [[0.24, -0.42], [0.30, -0.25]], 'rgba(232, 206, 190, 0.35)', 0.015);
  }

  // Heavy stitched crimson-dark butcher's apron (100% clipped interior!)
  pathFillStroke(
    ctx,
    (c) => traceApron(c, sway),
    makeLinearGrad(ctx, -0.42, -0.24, 0.42, 0.84, apL, apM, apS),
    null,
    0
  );

  ctx.save();
  ctx.beginPath();
  traceApron(ctx, sway);
  ctx.clip();

  if (!flash) {
    // Cool right-side vertical fold shadow
    poly(
      ctx,
      [[0.02, -0.24], [0.32, -0.24], [0.46 + sway * 0.25, 0.84], [0.02 + sway * 0.2, 0.86]],
      'rgba(14, 4, 8, 0.40)',
      null,
      0
    );
    // Contained dried blood blotches near lower hem
    poly(
      ctx,
      [[-0.38, 0.44], [-0.14, 0.38], [-0.04, 0.62], [-0.26, 0.82], [-0.48, 0.72]],
      makeLinearGrad(ctx, -0.38, 0.40, -0.06, 0.80, blL, blM, blS),
      null,
      0
    );
    poly(
      ctx,
      [[0.12, 0.48], [0.34, 0.42], [0.44, 0.72], [0.18, 0.76]],
      'rgba(78, 12, 18, 0.62)',
      null,
      0
    );
    // Vertical stitching seam & light leather fold line
    inkLine(ctx, [[-0.08, -0.20], [-0.06 + sway * 0.15, 0.74]], INK_SOFT, 0.026);
    inkLine(ctx, [[-0.24, 0.02], [-0.30 + sway * 0.2, 0.62]], 'rgba(182, 92, 92, 0.26)', 0.022);
    // Patch stitch marks on lower left
    inkLine(ctx, [[-0.34, 0.22], [-0.26, 0.22]], INK_SOFT, 0.02);
    inkLine(ctx, [[-0.34, 0.29], [-0.26, 0.29]], INK_SOFT, 0.02);
  }
  ctx.restore();

  // Crisp outer Gothic ink contour re-stroke for apron
  pathFillStroke(ctx, (c) => traceApron(c, sway), null, INK, 0.058);

  // Diagonal leather harness strap & iron waist belt
  shadedPoly(
    ctx,
    [[-0.34, -0.44], [-0.16, -0.46], [0.26, 0.14], [0.10, 0.16]],
    leL, leM, leS, INK, 0.042
  );
  shadedPoly(
    ctx,
    [[-0.44, 0.10], [0.35, 0.09], [0.36, 0.22], [-0.45, 0.23]],
    leL, leM, leS, INK, 0.046
  );
  // Central iron belt buckle
  shadedPoly(
    ctx,
    [[-0.14, 0.06], [0.06, 0.06], [0.06, 0.26], [-0.14, 0.26]],
    irL, irM, irS, INK, 0.04
  );
  if (!flash) {
    poly(ctx, [[-0.08, 0.11], [0.00, 0.11], [0.00, 0.21], [-0.08, 0.21]], '#140e0e', null, 0);
    // Side shackle ring on hip
    ctx.beginPath();
    ctx.arc(-0.34, 0.27, 0.085, 0, Math.PI * 2);
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.058;
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(-0.34, 0.27, 0.085, 0, Math.PI * 2);
    ctx.strokeStyle = '#6c7c8f';
    ctx.lineWidth = 0.028;
    ctx.stroke();
  }
}

function drawLeftPauldronAndCoils(ctx, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON);
  const [rmL] = flashRamp(flash, ...IRON_RIM);

  // Two short forged prison spikes on the pauldron
  shadedPoly(ctx, [[-0.80, -0.52], [-0.94, -0.74], [-0.66, -0.60]], rmL, irM, irS, INK, 0.04);
  shadedPoly(ctx, [[-0.56, -0.64], [-0.60, -0.88], [-0.42, -0.66]], rmL, irM, irS, INK, 0.04);

  // Curved heavy black-iron left pauldron
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.88, -0.26);
      c.quadraticCurveTo(-0.78, -0.72, -0.28, -0.62);
      c.lineTo(-0.24, -0.34);
      c.quadraticCurveTo(-0.56, -0.28, -0.88, -0.26);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.86, -0.70, -0.26, -0.28, irL, irM, irS),
    INK,
    0.056
  );

  if (!flash) {
    inkLine(ctx, [[-0.78, -0.50], [-0.34, -0.56]], 'rgba(166, 183, 201, 0.45)', 0.026);
    metalRivet(ctx, -0.74, -0.35, 0.028, rmL);
    metalRivet(ctx, -0.36, -0.44, 0.028, rmL);
  }

  // Wrapped prison chain coils across the shoulder/chest
  drawChainLink(ctx, -0.58, -0.24, 0.55, true, flash);
  drawChainLink(ctx, -0.46, -0.06, 0.62, false, flash);
  drawChainLink(ctx, -0.34, 0.08, 0.48, true, flash);
}

function drawCollarAndHood(ctx, glowing, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON);
  const [hL, hM, hS] = flashRamp(flash, ...HOOD);
  const [rmL] = flashRamp(flash, ...IRON_RIM);

  // Heavy riveted iron shackle collar around neck
  shadedPoly(
    ctx,
    [[-0.38, -0.50], [0.30, -0.48], [0.34, -0.30], [-0.36, -0.30]],
    irL, irM, irS, INK, 0.05
  );
  if (!flash) {
    metalRivet(ctx, -0.22, -0.39, 0.028, rmL);
    metalRivet(ctx, 0.16, -0.39, 0.028, rmL);
    // Tiny front collar ring
    ctx.beginPath();
    ctx.arc(-0.02, -0.29, 0.065, 0, Math.PI * 2);
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.052;
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(-0.02, -0.29, 0.065, 0, Math.PI * 2);
    ctx.strokeStyle = '#7f91a6';
    ctx.lineWidth = 0.024;
    ctx.stroke();
  }

  // Pointed Gothic executioner hood
  const traceHood = (c) => {
    c.moveTo(-0.38, -0.42);
    c.quadraticCurveTo(-0.32, -0.96, -0.04, -1.32);
    c.quadraticCurveTo(0.24, -1.04, 0.36, -0.42);
    c.quadraticCurveTo(0.02, -0.34, -0.38, -0.42);
    c.closePath();
  };

  pathFillStroke(
    ctx,
    traceHood,
    makeLinearGrad(ctx, -0.34, -1.28, 0.34, -0.38, hL, hM, hS),
    null,
    0
  );

  ctx.save();
  ctx.beginPath();
  traceHood(ctx);
  ctx.clip();

  if (!flash) {
    // Cool right shadow plane of hood
    poly(ctx, [[0.02, -1.34], [0.40, -0.40], [0.02, -0.34]], 'rgba(18, 4, 8, 0.42)', null, 0);
    // Center seam & cloth crease
    inkLine(ctx, [[-0.04, -1.28], [0.04, -0.84], [0.02, -0.44]], INK_SOFT, 0.028);
    inkLine(ctx, [[-0.22, -0.96], [-0.14, -0.54]], 'rgba(184, 72, 82, 0.32)', 0.022);
  }
  ctx.restore();

  pathFillStroke(ctx, traceHood, null, INK, 0.058);

  // Two deep recessed eye slits
  if (!flash) {
    poly(ctx, [[-0.14, -0.78], [0.02, -0.74], [0.01, -0.66], [-0.15, -0.70]], '#07090f', INK, 0.022);
    poly(ctx, [[0.10, -0.74], [0.27, -0.77], [0.26, -0.69], [0.09, -0.66]], '#07090f', INK, 0.022);

    // Contained crimson-amber ember gaze during WINDUP & THROW (zero blurry halo!)
    if (glowing) {
      poly(ctx, [[-0.12, -0.755], [0.00, -0.725], [-0.01, -0.685], [-0.12, -0.712]], '#f0483e', null, 0);
      poly(ctx, [[-0.08, -0.742], [-0.02, -0.725], [-0.02, -0.702], [-0.08, -0.716]], '#ffd4a3', null, 0);
      poly(ctx, [[0.11, -0.722], [0.24, -0.745], [0.24, -0.705], [0.11, -0.682]], '#f0483e', null, 0);
      poly(ctx, [[0.14, -0.715], [0.21, -0.728], [0.21, -0.706], [0.14, -0.694]], '#ffd4a3', null, 0);
    }
  }
}

function drawRightArmAndWeapon(ctx, windup, throwing, chainSway, flash) {
  const [skL, skM, skS] = flashRamp(flash, ...SKIN);
  const [irL, irM, irS] = flashRamp(flash, ...IRON);
  const [leL, leM, leS] = flashRamp(flash, ...LEATHER);

  const shoulderX = 0.24;
  const shoulderY = -0.22;

  if (throwing) {
    // THROW pose: outstretched arm & shackled gauntlet EXACTLY at THROW_HAND_ANCHOR (0.68, -0.02).
    // NO hanging chain or hook here — the live CHAIN_HOOK projectile attaches directly to this point!
    const hx = THROW_HAND_ANCHOR.x;
    const hy = THROW_HAND_ANCHOR.y;
    taperedLimb(ctx, shoulderX, shoulderY, hx - 0.14, hy - 0.06, 0.14, 0.11, skL, skM, skS, INK, 0.05);
    // Shackled iron bracer
    taperedLimb(ctx, hx - 0.24, hy - 0.09, hx - 0.06, hy - 0.02, 0.115, 0.11, irL, irM, irS, INK, 0.048);
    // Open leather gauntlet gripping the anchor ring
    shadedPoly(
      ctx,
      [[hx - 0.10, hy - 0.10], [hx + 0.05, hy - 0.09], [hx + 0.07, hy + 0.07], [hx - 0.09, hy + 0.08]],
      leL, leM, leS, INK, 0.046
    );
    // Open anchor iron ring centered right at (hx, hy) where live CHAIN_HOOK emerges
    ctx.beginPath();
    ctx.arc(hx + 0.01, hy, 0.068, 0, Math.PI * 2);
    ctx.strokeStyle = flash ? '#ffffff' : INK;
    ctx.lineWidth = 0.058;
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(hx + 0.01, hy, 0.068, 0, Math.PI * 2);
    ctx.strokeStyle = flash ? '#eef6ff' : '#8ea0b5';
    ctx.lineWidth = 0.026;
    ctx.stroke();
    return;
  }

  if (windup) {
    // WINDUP pose: arm raised & taut arched chain coiling forward, poised to hurl!
    const hx = 0.52;
    const hy = -0.34;
    taperedLimb(ctx, shoulderX, shoulderY, hx - 0.08, hy + 0.02, 0.14, 0.11, skL, skM, skS, INK, 0.05);
    // Iron bracer
    shadedPoly(
      ctx,
      [[hx - 0.16, hy - 0.08], [hx + 0.02, hy - 0.10], [hx + 0.04, hy + 0.10], [hx - 0.14, hy + 0.10]],
      irL, irM, irS, INK, 0.046
    );
    // Gauntlet fist
    shadedPoly(
      ctx,
      [[hx - 0.02, hy - 0.11], [hx + 0.14, hy - 0.08], [hx + 0.14, hy + 0.08], [-0.01 + hx, hy + 0.10]],
      leL, leM, leS, INK, 0.044
    );

    // 5 taut alternating oval iron links arcing overhead/forward (stays well within X <= 1.76!)
    const pts = [
      [0.64, -0.40, -0.42],
      [0.79, -0.48, -0.28],
      [0.95, -0.52, -0.02],
      [1.11, -0.48, 0.34],
      [1.24, -0.35, 0.62],
    ];
    for (let i = 0; i < pts.length; i++) {
      drawChainLink(ctx, pts[i][0], pts[i][1], pts[i][2], i % 2 === 0, flash);
    }

    // Forged barbed hook poised forward-right (tip ~1.72, strictly <= 1.78!)
    drawBarbedHook(ctx, 1.30, -0.24, 0.12, flash);

    // Subtle crisp metallic-crimson tension arcs (zero blurry glow!)
    if (!flash) {
      inkLine(ctx, [[0.84, -0.66], [1.14, -0.64], [1.38, -0.46]], 'rgba(240, 72, 62, 0.72)', 0.024);
      inkLine(ctx, [[1.18, -0.54], [1.46, -0.38]], 'rgba(255, 212, 163, 0.68)', 0.02);
    }
    return;
  }

  // CHASE pose: arm down-forward holding heavy catenary chain + dangling barbed hook
  const hx = 0.54;
  const hy = 0.08;
  taperedLimb(ctx, shoulderX, shoulderY, hx - 0.06, hy - 0.04, 0.14, 0.11, skL, skM, skS, INK, 0.05);
  // Shackled iron bracer
  taperedLimb(ctx, hx - 0.19, hy - 0.14, hx - 0.02, hy - 0.02, 0.11, 0.105, irL, irM, irS, INK, 0.046);
  // Gauntlet fist
  shadedPoly(
    ctx,
    [[hx - 0.08, hy - 0.08], [hx + 0.08, hy - 0.08], [hx + 0.09, hy + 0.08], [hx - 0.07, hy + 0.09]],
    leL, leM, leS, INK, 0.046
  );

  // Heavy catenary chain of 5 alternating oval black-iron links swaying naturally
  const sx = chainSway;
  const links = [
    [0.58, 0.22, 1.32],
    [0.64 + sx * 0.2, 0.36, 1.12],
    [0.74 + sx * 0.45, 0.49, 0.80],
    [0.88 + sx * 0.7, 0.57, 0.42],
    [1.04 + sx * 0.9, 0.61, 0.14],
  ];
  for (let i = 0; i < links.length; i++) {
    drawChainLink(ctx, links[i][0], links[i][1], links[i][2], i % 2 === 0, flash);
  }

  // Barbed hook dangling from final link (stays <= 1.72 even at max positive sway!)
  drawBarbedHook(ctx, 1.10 + sx, 0.62, 0.34 + sx * 0.6, flash);
}

export const animationFrequency = 0.18;

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const throwing = !dead && (e.isHookThrown === true || (e.hookThrowTimer || 0) > 0);
  const windup = !dead && !throwing && e.combatState === 'WINDUP';

  const phase = dead ? 0 : fc * animationFrequency;
  const stride = dead ? 0 : Math.sin(phase);
  const bob = dead ? 0 : Math.abs(Math.cos(phase)) * 0.04;
  const sway = dead ? 0 : Math.sin(phase - 0.6) * 0.09;
  const chainSway = dead ? 0 : Math.sin(phase - 0.4) * 0.11;

  const bodyTilt = windup ? -0.09 : (throwing ? 0.08 : 0);
  const bodyDx = windup ? -0.06 : (throwing ? 0.06 : 0);
  const bodyDy = windup ? 0.04 : (throwing ? 0.02 : -bob);

  beginSkin(ctx, e);

  // Legs stay grounded
  drawLegs(ctx, stride, windup, throwing, flash);

  if (throwing) {
    // Upper torso tilts forward while the THROW hand stays LOCKED at exact world-local (0.68, -0.02)!
    ctx.save();
    ctx.translate(bodyDx, bodyDy);
    ctx.rotate(bodyTilt);
    drawTorsoAndApron(ctx, sway, flash);
    drawLeftPauldronAndCoils(ctx, flash);
    drawCollarAndHood(ctx, true, flash);
    ctx.restore();

    // Drawn OUTSIDE the tilt transform so THROW_HAND_ANCHOR aligns 100% pixel-exact with hazardsRenderer.lua!
    drawRightArmAndWeapon(ctx, false, true, 0, flash);
  } else {
    ctx.save();
    ctx.translate(bodyDx, bodyDy);
    ctx.rotate(bodyTilt);
    drawTorsoAndApron(ctx, sway, flash);
    drawLeftPauldronAndCoils(ctx, flash);
    drawCollarAndHood(ctx, windup, flash);
    drawRightArmAndWeapon(ctx, windup, false, chainSway, flash);
    ctx.restore();
  }

  endSkin(ctx);
}
