/**
 * love-app/tools/skins/enemies/stalker.mjs
 * #9 — Verme Sepulcral (STALKER) — Lote 3: Praga, Vermes & Parasitas
 * Neo-Arcane / Gothic Ink overhaul (top-down burrowing annelid facing +X, centered y=0 pivot):
 * - 6 rounded cylindrical segmented rings with deep inter-ring folds, wet pale dorsal highlights,
 *   backward-raked digging bristles (flare in WINDUP, flatten in DASH), and reinforced dark-clay
 *   clitellum collar (i === 4) with calcified digging ridges
 * - Armored split-petal cephalic maw with concentric crimson-to-abyss gullet (replaces flat
 *   black diamond), 4 curved ivory main fangs with darkened crimson bases & inner pharyngeal teeth
 * - Expressive poses fixing the legacy baker bug:
 *     CHASE (f0..f5 + 4 HD): sinuous peristaltic annelid wave
 *     WINDUP (combatState==='WINDUP' || dashState==='aim'): coiled accordion compression,
 *       flared bristles, expanding split-petal maw exposing crimson throat
 *     DASH (dashState==='dashing' || 'dash'): sleek stretched projectile lunge, wide-open
 *       maw showing all inner teeth, and crisp inked dust/wind speed lines
 *
 * Envelope guardrail: baseRadius=12, MOB_CELL=160, prefScale=2.8, maxHalf=72 px (2.14 u).
 * All pixels across all 8 frames stay inside [-1.84..+1.84] x [-1.28..+1.28] so
 * scaleFactor=2.8 stays locked uniformly.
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
  flashRamp,
} from '../skinStyle.mjs';

const SKIN = ['#ecd09c', '#be8e58', '#5e3c26'];
const CLITELLUM = ['#9e6e48', '#6b452d', '#341e15'];
const BRISTLE = ['#7d5538', '#4a2e1f', '#21130e'];
const BONE = [BONE_LIGHT, BONE_MID, BONE_DARK];

function drawBristles(ctx, x, y, h, idx, aiming, dashing, flash) {
  if (idx === 0) return;
  const [brL, brM, brS] = flashRamp(flash, ...BRISTLE);
  const len = (aiming ? 0.24 : dashing ? 0.14 : 0.18) + (idx === 4 ? 0.04 : 0);
  const rake = aiming ? -0.10 : dashing ? -0.26 : -0.18;

  for (const side of [-1, 1]) {
    shadedPoly(
      ctx,
      [
        [x + 0.06, y + side * (h - 0.05)],
        [x + rake, y + side * (h + len)],
        [x - 0.10, y + side * (h - 0.06)],
      ],
      brL, brM, brS, INK, 0.048
    );
  }
}

function drawRing(ctx, x, y, h, rx, idx, aiming, dashing, flash) {
  const isClitellum = idx === 4;
  const [lC, mC, sC] = flashRamp(flash, ...(isClitellum ? CLITELLUM : SKIN));

  drawBristles(ctx, x, y, h, idx, aiming, dashing, flash);

  // Rounded cylindrical annelid segment (replaces paper-cutout heptagons)
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(x - rx * 0.85, y - h * 0.72);
      c.quadraticCurveTo(x + rx * 0.05, y - h * 1.16, x + rx * 0.92, y - h * 0.62);
      c.quadraticCurveTo(x + rx * 1.12, y, x + rx * 0.92, y + h * 0.62);
      c.quadraticCurveTo(x + rx * 0.05, y + h * 1.16, x - rx * 0.85, y + h * 0.72);
      c.quadraticCurveTo(x - rx * 1.06, y, x - rx * 0.85, y - h * 0.72);
      c.closePath();
    },
    makeLinearGrad(ctx, x - rx * 0.4, y - h, x + rx * 0.6, y + h, lC, mC, sC),
    INK,
    0.068
  );

  if (!flash) {
    // Deep lower-side shadow fold
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(x - rx * 0.62, y + h * 0.28);
        c.quadraticCurveTo(x + rx * 0.12, y + h * 0.72, x + rx * 0.84, y + h * 0.36);
        c.quadraticCurveTo(x + rx * 0.66, y + h * 0.78, x + rx * 0.05, y + h * 0.94);
        c.quadraticCurveTo(x - rx * 0.48, y + h * 0.82, x - rx * 0.62, y + h * 0.28);
        c.closePath();
      },
      'rgba(32, 18, 12, 0.36)',
      null,
      0
    );

    // Subtle organic rib fold crease
    inkLine(ctx, [[x + rx * 0.30, y - h * 0.76], [x + rx * 0.44, y], [x + rx * 0.30, y + h * 0.76]], INK_SOFT, 0.03);

    // Top-left wet pale highlight arc
    inkLine(
      ctx,
      [[x - rx * 0.42, y - h * 0.66], [x + rx * 0.08, y - h * 0.80], [x + rx * 0.44, y - h * 0.56]],
      isClitellum ? 'rgba(224, 188, 146, 0.36)' : 'rgba(255, 244, 214, 0.48)',
      0.038
    );

    // Calcified digging ridges on the dark clitellum collar
    if (isClitellum) {
      inkLine(ctx, [[x - 0.10, y - h * 0.42], [x + 0.08, y - h * 0.42]], '#d8c5a0', 0.034);
      inkLine(ctx, [[x - 0.12, y], [x + 0.10, y]], '#d8c5a0', 0.036);
      inkLine(ctx, [[x - 0.10, y + h * 0.42], [x + 0.08, y + h * 0.42]], '#d8c5a0', 0.034);
    }
  }
}

function drawTailTip(ctx, x, y, flash) {
  const [lC, mC, sC] = flashRamp(flash, ...CLITELLUM);
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(x + 0.14, y - 0.16);
      c.quadraticCurveTo(x - 0.16, y - 0.12, x - 0.34, y);
      c.quadraticCurveTo(x - 0.16, y + 0.12, x + 0.14, y + 0.16);
      c.closePath();
    },
    makeLinearGrad(ctx, x + 0.10, y - 0.14, x - 0.32, y + 0.14, lC, mC, sC),
    INK,
    0.064
  );
  if (!flash) {
    inkLine(ctx, [[x + 0.04, y - 0.08], [x - 0.22, y - 0.02]], 'rgba(235, 200, 155, 0.32)', 0.028);
  }
}

function drawMaw(ctx, hy, aiming, dashing, flash) {
  const [lC, mC, sC] = flashRamp(flash, ...SKIN);
  const [clL, clM, clS] = flashRamp(flash, ...CLITELLUM);
  const [bL, bM, bS] = flashRamp(flash, ...BONE);
  const gape = dashing ? 0.16 : aiming ? 0.09 : 0.02;

  ctx.save();
  ctx.translate(0.46, hy);

  // 1. Armored split-petal cephalic collar (4 fleshy/calcified lips opening radially)
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(1, side);
    // Outer fleshy-ochre jaw petal
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.14, 0.02);
        c.quadraticCurveTo(-0.08, 0.44 + gape * 0.5, 0.24, 0.52 + gape);
        c.quadraticCurveTo(0.54, 0.46 + gape, 0.68, 0.18 + gape * 0.6);
        c.lineTo(0.44, 0.02);
        c.closePath();
      },
      makeLinearGrad(ctx, -0.06, 0.04, 0.62, 0.48 + gape, lC, mC, sC),
      INK,
      0.07
    );
    // Darker calcified brow ridge along outer petal rim
    if (!flash) {
      inkLine(ctx, [[0.0, 0.38 + gape * 0.4], [0.28, 0.45 + gape * 0.85], [0.54, 0.30 + gape * 0.7]], clS, 0.04);
      inkLine(ctx, [[0.04, 0.26 + gape * 0.3], [0.24, 0.34 + gape * 0.7]], 'rgba(255, 244, 214, 0.38)', 0.026);
    }
    ctx.restore();
  }

  // 2. Concentric crimson-to-abyss gullet cavity (replaces flat black diamond!)
  const rxG = 0.34 + gape * 0.45;
  const ryG = 0.28 + gape * 0.95;
  pathFillStroke(
    ctx,
    (c) => {
      c.ellipse(0.30, 0, rxG, ryG, 0, 0, Math.PI * 2);
    },
    flash ? '#d8ecff' : '#5e1424',
    INK,
    0.056
  );
  if (!flash) {
    ctx.beginPath();
    ctx.ellipse(0.28, 0, rxG * 0.76, ryG * 0.74, 0, 0, Math.PI * 2);
    ctx.fillStyle = '#2b0812';
    ctx.fill();
    ctx.beginPath();
    ctx.ellipse(0.24, 0, rxG * 0.48, ryG * 0.48, 0, 0, Math.PI * 2);
    ctx.fillStyle = '#110409';
    ctx.fill();

    // Inner pharyngeal ring teeth visible on WINDUP & DASH!
    if (aiming || dashing) {
      const dentCount = 5;
      for (let i = 0; i < dentCount; i++) {
        const a = -1.2 + (i / (dentCount - 1)) * 2.4;
        const tx = 0.26 + Math.cos(a) * rxG * 0.62;
        const ty = Math.sin(a) * ryG * 0.62;
        poly(
          ctx,
          [
            [tx - 0.05, ty - 0.035],
            [tx + 0.06, ty],
            [tx - 0.05, ty + 0.035],
          ],
          BONE_MID,
          INK,
          0.024
        );
      }
    }
  }

  // 3. 4 curved ivory main fangs framing the maw (bloody darkened roots!)
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(1, side);
    const flare = dashing ? 0.14 : aiming ? 0.08 : 0;

    // Rear lateral grasping fang
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.16, 0.26 + gape * 0.65);
        c.quadraticCurveTo(0.32, 0.42 + gape * 0.85, 0.56, 0.22 + flare * 0.4);
        c.quadraticCurveTo(0.38, 0.24 + gape * 0.5, 0.30, 0.16 + gape * 0.45);
        c.closePath();
      },
      makeLinearGrad(ctx, 0.18, 0.24 + gape * 0.5, 0.54, 0.22, bS, bM, bL),
      INK,
      0.048
    );

    // Front piercing curving fang
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.40, 0.22 + gape * 0.75);
        c.quadraticCurveTo(0.68, 0.28 + gape * 0.9, 0.86, 0.04 + flare * 0.3);
        c.quadraticCurveTo(0.66, 0.10 + gape * 0.4, 0.48, 0.10 + gape * 0.5);
        c.closePath();
      },
      makeLinearGrad(ctx, 0.42, 0.16 + gape * 0.5, 0.84, 0.04, '#8a2a38', bM, bL),
      INK,
      0.048
    );
    ctx.restore();
  }

  ctx.restore();
}

function drawDashSpeedLines(ctx, flash) {
  const col = flash ? '#ffffff' : 'rgba(248, 224, 174, 0.82)';
  ctx.save();
  inkLine(ctx, [[-1.34, -0.58], [-0.52, -0.58]], INK, 0.075);
  inkLine(ctx, [[-1.34, -0.58], [-0.52, -0.58]], col, 0.032);
  inkLine(ctx, [[-1.44, 0.58], [-0.62, 0.58]], INK, 0.075);
  inkLine(ctx, [[-1.44, 0.58], [-0.62, 0.58]], col, 0.032);
  inkLine(ctx, [[-1.18, 0.0], [-1.52, 0.0]], col, 0.038);
  ctx.restore();
}

function drawParts(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const aiming = !dead && (e.combatState === 'WINDUP' || e.dashState === 'aim');
  const dashing = !dead && !aiming && (e.dashState === 'dashing' || e.dashState === 'dash');
  const phase = dead ? 0 : fc * 0.18;

  beginSkin(ctx, e);

  // Squash & stretch locked inside envelope [-1.84..+1.84] x [-1.28..+1.28]
  if (dashing) {
    ctx.scale(1.13, 0.88);
  } else if (aiming) {
    ctx.scale(0.84, 1.12);
  }

  // Slight horizontal re-centering so maw + tail balance around (0, 0) pivot
  ctx.translate(-0.08, 0);

  if (dashing) {
    drawDashSpeedLines(ctx, flash);
  }

  // 6 peristaltic rings from tail tip -> clitellum -> neck
  const ringCount = 6;
  const ringXs = [];
  const ringYs = [];
  for (let i = 0; i < ringCount; i++) {
    const wave = phase - i * 0.82;
    const x = -1.06 + i * 0.275 + (dead || aiming ? 0 : Math.cos(wave) * 0.045);
    const y = dead ? 0 : Math.sin(wave) * (aiming ? 0.025 : dashing ? 0.045 : 0.12);
    ringXs.push(x);
    ringYs.push(y);
  }

  // Draw tail tip behind ring 0
  drawTailTip(ctx, ringXs[0] - 0.12, ringYs[0], flash);

  // Draw rings 0..5 back-to-front so each thicker ring overlaps the previous cleanly
  for (let i = 0; i < ringCount; i++) {
    const pulse = dead ? 1 : 1 + Math.sin(phase * 1.4 - i * 0.7) * (aiming ? 0.06 : 0.03);
    const h = (0.17 + i * 0.056) * pulse;
    const rx = 0.22 + i * 0.014;
    drawRing(ctx, ringXs[i], ringYs[i], h, rx, i, aiming, dashing, flash);
  }

  // Armored split-petal cephalic maw & curved ivory fangs
  drawMaw(ctx, ringYs[ringCount - 1] * 0.65, aiming, dashing, flash);

  endSkin(ctx);
}

export const animationFrequency = 0.18;
export function draw(e) {
  drawParts(e);
}
export function drawBody(e) {
  drawParts(e);
}
export function drawLive() {}
