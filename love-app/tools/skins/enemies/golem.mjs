/**
 * love-app/tools/skins/enemies/golem.mjs
 * #25 — Golem de Concreto (GOLEM) — Lote 6: Colossos de Pedra, Basalto & Ferro Oxidado (1/4)
 * Neo-Arcane / Gothic Ink overhaul ("Monólito de Almas Aprisionadas", facing +X):
 * - Faceted weathered imperial limestone monolith torso (100% clipped ctx.clip() + INK re-stroke!)
 *   with chipped edges, top-left sunlit bevel, cool right-side shadow plane & subtle embedded
 *   bleached bone fragments buried in the concrete (faithful to "ossos triturados gemem dentro do bloco")
 * - 3 bent/twisted dark-iron rebar rods erupting from rust-rimmed concrete shoulder sockets
 * - Branched central chest reliquary fissure replicated 1:1 in love-app/src/render/hordeRenderer.lua:837
 *   with contained trapped-soul amber ember (pulses & blazes bright when damaged or attacking)
 * - Sunken stepped-stone monolith head with Gothic arch brow & deep recessed glowing amber eye slit
 * - Colossal chiseled stone arms & knuckle-ridged boulder fists bound by riveted dark-iron straps
 * - Genuine heavy lumbering stride across CHASE:0..5, raised seismic WINDUP, and grounded rubble STRIKE
 *
 * Envelope guardrail: baseRadius=24, MOB_CELL=160, prefScale=1.5833, maxHalf=72 px (1.8947 R).
 * All pixels across all 8 frames (CHASE:0..5, WINDUP:0, STRIKE:0) stay strictly inside
 * X ∈ [-1.52, +1.64], Y ∈ [-1.62, +1.28] so scaleFactor=1.5833 locks uniformly.
 */

import { getSkinCtx, getSkinFrameCount } from '../skinContext.mjs';
import {
  INK,
  INK_SOFT,
  BONE_LIGHT,
  BONE_MID,
  BONE_DARK,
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

export const animationFrequency = 0.14;

const LIMESTONE = ['#bcc1c4', '#7e878f', '#39414a'];
const LIMESTONE_DARK = ['#6c757e', '#434b54', '#1d232b'];
const REBAR_IRON = ['#575d66', '#2e333b', '#12151a'];
const RUST_TRIM = ['#8f5536', '#59311d', '#29150b'];
const SOUL_AMBER = ['#fff4ba', '#ff9d26', '#b8420c'];

function traceTorso(c) {
  c.moveTo(-0.82, -0.46);
  c.lineTo(-0.58, -0.78);
  c.lineTo(-0.20, -0.82);
  c.lineTo(0.28, -0.80);
  c.lineTo(0.68, -0.68);
  c.lineTo(0.84, -0.34);
  c.lineTo(0.70, 0.24);
  c.lineTo(0.56, 0.56);
  c.lineTo(-0.58, 0.58);
  c.lineTo(-0.74, 0.18);
  c.closePath();
}

function drawRebarProtrusions(ctx, ox, oy, flash) {
  const [irL, irM] = flashRamp(flash, ...REBAR_IRON);
  const [, ruM, ruS] = flashRamp(flash, ...RUST_TRIM);

  const rods = [
    [[-0.68, -0.74], [-0.74, -0.96], [-0.86, -1.16]],
    [[-0.44, -0.78], [-0.46, -0.94], [-0.52, -1.06]],
    [[0.58, -0.72], [0.68, -0.92], [0.78, -1.10]],
  ];

  for (const pts of rods) {
    const [sx, sy] = pts[0];
    const [mx, my] = pts[1];
    const [ex, ey] = pts[2];
    const rPts = [[sx + ox, sy + oy], [mx + ox, my + oy], [ex + ox, ey + oy]];
    // Rust-rimmed socket collar
    if (!flash) {
      ctx.beginPath();
      ctx.ellipse(sx + ox, sy + oy, 0.085, 0.05, 0, 0, Math.PI * 2);
      ctx.fillStyle = ruS;
      ctx.fill();
    }
    inkLine(ctx, rPts, INK, 0.095);
    inkLine(ctx, rPts, irM, 0.046);
    if (!flash) {
      inkLine(ctx, [[sx + ox - 0.01, sy + oy], [mx + ox - 0.01, my + oy]], irL, 0.018);
      inkLine(ctx, [[sx + ox, sy + oy], [sx + ox + (mx - sx) * 0.45, sy + oy + (my - sy) * 0.45]], ruM, 0.024);
    }
  }
}

function drawLegs(ctx, stride, windup, strike, flash) {
  const [lmL, lmM, lmS] = flashRamp(flash, ...LIMESTONE);
  const [ldL, ldM, ldS] = flashRamp(flash, ...LIMESTONE_DARK);
  const [irL, irM, irS] = flashRamp(flash, ...REBAR_IRON);

  const braced = windup || strike;
  const rx = braced ? -0.44 : (-0.36 - stride * 0.14);
  const fx = braced ? 0.40 : (0.34 + stride * 0.14);
  const rLift = braced ? 0 : Math.max(0, -stride) * 0.09;
  const fLift = braced ? 0 : Math.max(0, stride) * 0.09;

  // Rear chiseled stone pillar leg
  shadedPoly(
    ctx,
    [[rx - 0.24, 0.36 - rLift * 0.5], [rx + 0.22, 0.36 - rLift * 0.5], [rx + 0.20, 0.84 - rLift], [rx - 0.26, 0.86 - rLift]],
    ldL, ldM, ldS, INK, 0.058
  );
  shadedPoly(
    ctx,
    [[rx - 0.30, 0.80 - rLift], [rx + 0.22, 0.80 - rLift], [rx + 0.26, 1.00 - rLift], [rx - 0.30, 1.00 - rLift]],
    ldM, ldS, '#10141a', INK, 0.058
  );
  // Iron shin clamp
  shadedPoly(
    ctx,
    [[rx - 0.26, 0.60 - rLift * 0.7], [rx + 0.21, 0.60 - rLift * 0.7], [rx + 0.21, 0.70 - rLift * 0.7], [rx - 0.26, 0.70 - rLift * 0.7]],
    irM, irS, '#0a0d12', INK, 0.04
  );

  // Front chiseled stone pillar leg
  shadedPoly(
    ctx,
    [[fx - 0.24, 0.36 - fLift * 0.5], [fx + 0.26, 0.36 - fLift * 0.5], [fx + 0.24, 0.84 - fLift], [fx - 0.22, 0.84 - fLift]],
    lmL, lmM, lmS, INK, 0.06
  );
  shadedPoly(
    ctx,
    [[fx - 0.24, 0.80 - fLift], [fx + 0.30, 0.78 - fLift], [fx + 0.34, 1.00 - fLift], [fx - 0.24, 1.02 - fLift]],
    ldL, ldM, ldS, INK, 0.06
  );
  // Iron shin clamp + rivet
  shadedPoly(
    ctx,
    [[fx - 0.24, 0.58 - fLift * 0.7], [fx + 0.26, 0.58 - fLift * 0.7], [fx + 0.26, 0.69 - fLift * 0.7], [fx - 0.24, 0.69 - fLift * 0.7]],
    irL, irM, irS, INK, 0.042
  );
  if (!flash) {
    metalRivet(ctx, fx + 0.08, 0.635 - fLift * 0.7, 0.028, '#c8d2de');
    inkLine(ctx, [[fx - 0.14, 0.42 - fLift * 0.5], [fx - 0.04, 0.56 - fLift * 0.6]], INK_SOFT, 0.028);
  }
}

function drawBoulderArm(ctx, shoulderX, shoulderY, fistX, fistY, isFront, windup, strike, flash) {
  const [lmL, lmM, lmS] = flashRamp(flash, ...LIMESTONE);
  const [ldL, ldM, ldS] = flashRamp(flash, ...LIMESTONE_DARK);
  const [irL, irM, irS] = flashRamp(flash, ...REBAR_IRON);
  const [aL, aM] = flashRamp(flash, ...SOUL_AMBER);

  const cL = isFront ? lmL : ldL;
  const cM = isFront ? lmM : ldM;
  const cS = isFront ? lmS : ldS;

  // Thick upper stone arm bridge
  const dx = fistX - shoulderX;
  const dy = fistY - shoulderY;
  const len = Math.hypot(dx, dy) || 1;
  const nx = (-dy / len) * 0.17;
  const ny = (dx / len) * 0.17;
  shadedPoly(
    ctx,
    [
      [shoulderX + nx, shoulderY + ny],
      [fistX + nx * 0.85, fistY + ny * 0.85],
      [fistX - nx * 0.85, fistY - ny * 0.85],
      [shoulderX - nx, shoulderY - ny],
    ],
    cL, cM, cS, INK, 0.056
  );

  // Mid-arm iron shackle band
  const mx = (shoulderX + fistX) * 0.5;
  const my = (shoulderY + fistY) * 0.5;
  shadedPoly(
    ctx,
    [
      [mx + nx * 1.12 - (dx / len) * 0.06, my + ny * 1.12 - (dy / len) * 0.06],
      [mx + nx * 1.12 + (dx / len) * 0.06, my + ny * 1.12 + (dy / len) * 0.06],
      [mx - nx * 1.12 + (dx / len) * 0.06, my - ny * 1.12 + (dy / len) * 0.06],
      [mx - nx * 1.12 - (dx / len) * 0.06, my - ny * 1.12 - (dy / len) * 0.06],
    ],
    irL, irM, irS, INK, 0.04
  );

  // Faceted chiseled boulder fist (pentagonal/chamfered monolith, NOT a flat box!)
  const fistPts = [
    [fistX - 0.30, fistY - 0.24],
    [fistX - 0.12, fistY - 0.36],
    [fistX + 0.24, fistY - 0.32],
    [fistX + 0.38, fistY - 0.08],
    [fistX + 0.34, fistY + 0.26],
    [fistX + 0.10, fistY + 0.38],
    [fistX - 0.28, fistY + 0.32],
    [fistX - 0.36, fistY + 0.04],
  ];
  shadedPoly(ctx, fistPts, cL, cM, cS, INK, 0.064);

  if (!flash) {
    // Cool lower stone shadow facet
    poly(
      ctx,
      [[fistX - 0.32, fistY + 0.08], [fistX + 0.36, fistY + 0.08], [fistX + 0.32, fistY + 0.26], [fistX + 0.10, fistY + 0.36], [fistX - 0.26, fistY + 0.30]],
      'rgba(16, 22, 30, 0.38)', null, 0
    );
    // Sunlit top-left knuckle bevel
    poly(
      ctx,
      [[fistX - 0.27, fistY - 0.22], [fistX - 0.11, fistY - 0.32], [fistX + 0.21, fistY - 0.29], [fistX + 0.16, fistY - 0.16], [fistX - 0.20, fistY - 0.14]],
      'rgba(220, 228, 234, 0.28)', null, 0
    );
    // Iron wrist/knuckle binding strap
    shadedPoly(
      ctx,
      [[fistX - 0.33, fistY - 0.04], [fistX + 0.35, fistY - 0.04], [fistX + 0.34, fistY + 0.09], [fistX - 0.34, fistY + 0.09]],
      irL, irM, irS, INK, 0.036
    );
    metalRivet(ctx, fistX - 0.18, fistY + 0.025, 0.026, '#c8d2de');
    metalRivet(ctx, fistX + 0.18, fistY + 0.025, 0.026, '#c8d2de');

    // Knuckle ridge notches
    inkLine(ctx, [[fistX - 0.12, fistY - 0.32], [fistX - 0.12, fistY - 0.10]], INK_SOFT, 0.03);
    inkLine(ctx, [[fistX + 0.10, fistY - 0.30], [fistX + 0.10, fistY - 0.10]], INK_SOFT, 0.03);

    // Seismic amber seam glow across knuckles on WINDUP / STRIKE
    if (windup || strike) {
      inkLine(ctx, [[fistX - 0.24, fistY - 0.18], [fistX - 0.04, fistY - 0.24], [fistX + 0.22, fistY - 0.16]], aM, 0.055);
      inkLine(ctx, [[fistX - 0.20, fistY - 0.19], [fistX - 0.04, fistY - 0.24], [fistX + 0.18, fistY - 0.17]], aL, 0.024);
    }
  }
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const windup = !dead && e.combatState === 'WINDUP';
  const strike = !dead && e.combatState === 'STRIKE';
  const damage = Math.max(0, 1 - (e.hp ?? 1) / (e.maxHp || 1));
  const split = dead ? e.deathPose * 0.3 : 0;

  const phase = fc * animationFrequency;
  const stride = dead ? 0 : Math.sin(phase);
  const lift = dead ? 0 : Math.abs(Math.cos(phase));
  const pulse = 0.5 + 0.5 * Math.sin(phase * 2);

  const swayY = (windup || strike) ? (strike ? 0.08 : -0.05) : (-lift * 0.045);
  const leanX = strike ? 0.14 : (windup ? -0.06 : stride * 0.05);

  const [lmL, lmM, lmS] = flashRamp(flash, ...LIMESTONE);
  const [ldL, ldM, ldS] = flashRamp(flash, ...LIMESTONE_DARK);
  const [irL, irM, irS] = flashRamp(flash, ...REBAR_IRON);
  const [aL, aM, aS] = flashRamp(flash, ...SOUL_AMBER);
  const [bnL, bnM, bnD] = flashRamp(flash, BONE_LIGHT, BONE_MID, BONE_DARK);

  beginSkin(ctx, e);

  // 1. Heavy chiseled stone pillar legs
  drawLegs(ctx, stride, windup, strike, flash);

  // 2. Rear colossal arm (drawn behind torso for crisp 3/4 depth)
  const rearFistX = windup ? -0.96 : (strike ? 0.48 : (-0.98 - stride * 0.18 - split));
  const rearFistY = windup ? -1.06 : (strike ? 0.56 : (0.12 - stride * 0.14 + swayY + split));
  drawBoulderArm(ctx, -0.58 + leanX, -0.34 + swayY, rearFistX, rearFistY, false, windup, strike, flash);

  // 3. Twisted iron rebar rods protruding from shoulders & concrete crown
  drawRebarProtrusions(ctx, leanX, swayY, flash);

  // 4. Faceted monolithic limestone torso (100% clipped!)
  ctx.save();
  ctx.translate(leanX, swayY);

  pathFillStroke(ctx, traceTorso, makeLinearGrad(ctx, -0.82, -0.82, 0.84, 0.58, lmL, lmM, lmS), null, 0);

  ctx.save();
  ctx.beginPath();
  traceTorso(ctx);
  ctx.clip();

  if (!flash) {
    // Cool right-side deep stone shadow plane
    poly(ctx, [[0.14, -0.84], [0.88, -0.84], [0.88, 0.62], [0.08, 0.62]], 'rgba(20, 28, 38, 0.44)', null, 0);
    // Sunlit top-left chiseled limestone bevel
    poly(ctx, [[-0.84, -0.46], [-0.58, -0.78], [0.24, -0.80], [0.16, -0.60], [-0.48, -0.60], [-0.66, -0.36]], 'rgba(232, 236, 238, 0.30)', null, 0);

    // Chisel fracture & masonry lines
    inkLine(ctx, [[-0.72, -0.18], [-0.42, -0.10], [-0.30, 0.04]], INK_SOFT, 0.028);
    inkLine(ctx, [[0.40, -0.54], [0.56, -0.30], [0.76, -0.22]], INK_SOFT, 0.028);
    inkLine(ctx, [[-0.56, 0.24], [-0.28, 0.30]], INK_SOFT, 0.024);

    // Subtle bleached bone fragments partially buried in the concrete monolith
    // (lower-left rib/femur shard & upper-right skull/rib sliver)
    poly(ctx, [[-0.64, 0.08], [-0.48, -0.02], [-0.42, 0.06], [-0.58, 0.16]], bnM, INK, 0.026);
    inkLine(ctx, [[-0.60, 0.08], [-0.48, 0.01]], bnL, 0.016);
    poly(ctx, [[0.40, -0.42], [0.54, -0.48], [0.58, -0.40], [0.44, -0.34]], bnD, INK, 0.024);

    // Heavy iron tension strap bolted across lower waist
    shadedPoly(ctx, [[-0.84, 0.30], [0.80, 0.28], [0.80, 0.42], [-0.84, 0.44]], irL, irM, irS, INK, 0.036);
    for (const rx of [-0.52, -0.24, 0.28, 0.54]) {
      metalRivet(ctx, rx, 0.36, 0.026, '#c8d2de');
    }

    // Chipped concrete specks
    ctx.fillStyle = 'rgba(28, 34, 42, 0.45)';
    ctx.fillRect(-0.56, -0.46, 0.08, 0.06);
    ctx.fillRect(0.32, -0.18, 0.07, 0.06);
    ctx.fillRect(-0.34, -0.58, 0.06, 0.05);
  }

  ctx.restore();
  pathFillStroke(ctx, traceTorso, null, INK, 0.066);

  // Central chest reliquary fissure (matched 1:1 in love-app/src/render/hordeRenderer.lua:837!)
  const mainRift = [[-0.22, -0.36], [-0.04, -0.10], [-0.16, 0.12], [0.04, 0.36]];
  const rightBranch = [[-0.04, -0.10], [0.18, -0.02], [0.28, 0.12]];
  const leftBranch = [[-0.16, 0.12], [-0.36, 0.18]];
  if (!flash) {
    // Deep recessed dark rift cavity
    inkLine(ctx, mainRift, INK, 0.135);
    inkLine(ctx, rightBranch, INK, 0.095);
    inkLine(ctx, leftBranch, INK, 0.085);

    const activeGlow = windup || strike || damage > 0.45;
    if (activeGlow) {
      inkLine(ctx, mainRift, aM, 0.072);
      inkLine(ctx, rightBranch, aM, 0.046);
      inkLine(ctx, leftBranch, aM, 0.042);
      inkLine(ctx, mainRift, aL, 0.032);
    } else {
      // Subtle pulsing trapped-soul ember in idle state
      const glowW = 0.042 + pulse * 0.014;
      inkLine(ctx, mainRift, aS, glowW);
      inkLine(ctx, rightBranch, aS, 0.026);
      inkLine(ctx, leftBranch, aS, 0.024);
      inkLine(ctx, [[-0.08, -0.14], [-0.14, 0.08]], aM, 0.028);
    }
  }

  // 5. Sunken monolithic stone head with Gothic arch brow & deep recessed amber visor
  const headPts = [
    [-0.36, -0.58],
    [-0.34, -1.00],
    [-0.18, -1.14],
    [0.18, -1.14],
    [0.36, -0.98],
    [0.38, -0.56],
  ];
  shadedPoly(ctx, headPts, lmL, lmM, lmS, INK, 0.06);
  if (!flash) {
    // Cool right shadow facet on monolith head
    poly(ctx, [[0.10, -1.12], [0.18, -1.12], [0.34, -0.97], [0.36, -0.58], [0.12, -0.58]], 'rgba(20, 28, 38, 0.42)', null, 0);
    // Recessed dark Gothic ocular trough
    poly(ctx, [[-0.24, -0.84], [0.28, -0.86], [0.26, -0.68], [-0.22, -0.66]], '#10141c', INK, 0.032);
    // Contained amber eye-slit glow (NOT a flat rectangle!)
    const slitH = (windup || strike) ? 0.062 : 0.042;
    inkLine(ctx, [[-0.16, -0.75], [0.22, -0.76]], (windup || strike) ? aM : aS, slitH * 1.5);
    inkLine(ctx, [[-0.14, -0.75], [0.20, -0.76]], (windup || strike) ? aL : aM, slitH * 0.72);
    // Stone brow notch
    inkLine(ctx, [[-0.16, -1.12], [-0.10, -0.98]], INK_SOFT, 0.03);
    inkLine(ctx, [[0.14, -1.12], [0.10, -0.98]], INK_SOFT, 0.026);
  }

  ctx.restore();

  // 6. Front colossal boulder arm & iron-banded fist (in front of torso)
  const frontFistX = windup ? 0.94 : (strike ? 1.06 : (0.94 + stride * 0.20 + split));
  const frontFistY = windup ? -1.04 : (strike ? 0.56 : (0.14 + stride * 0.14 + swayY + split));
  drawBoulderArm(ctx, 0.56 + leanX, -0.34 + swayY, frontFistX, frontFistY, true, windup, strike, flash);

  // 7. Grounded Neo-Arcane seismic rubble & fissure on STRIKE (replaces floating cartoon zigzag!)
  if (strike && !flash) {
    // Ground fracture wedge emanating right underneath slammed fists
    shadedPoly(
      ctx,
      [[0.22, 0.96], [0.52, 0.86], [0.84, 0.94], [1.18, 0.84], [1.54, 0.98], [1.22, 1.06], [0.82, 1.02], [0.46, 1.08]],
      ldM, ldS, '#0e1218', INK, 0.042
    );
    // Glowing amber seismic crack line inside the ground fracture
    inkLine(ctx, [[0.28, 0.97], [0.54, 0.92], [0.84, 0.98], [1.16, 0.91], [1.48, 0.98]], aM, 0.068);
    inkLine(ctx, [[0.32, 0.97], [0.54, 0.92], [0.84, 0.98], [1.16, 0.91], [1.42, 0.98]], aL, 0.03);
    // Crisp tossed limestone rubble shards
    poly(ctx, [[0.34, 0.84], [0.44, 0.72], [0.50, 0.84]], lmM, INK, 0.03);
    poly(ctx, [[1.32, 0.86], [1.44, 0.70], [1.50, 0.84]], lmL, INK, 0.03);
    poly(ctx, [[1.10, 1.06], [1.22, 1.16], [1.30, 1.06]], ldL, INK, 0.028);
  }

  endSkin(ctx);
}

export function drawDying(de, t) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, t * 5);
  ctx.scale(1 + t * 0.05, Math.max(0.25, 1 - t * 0.4));
  draw(de);
  ctx.restore();
}
