/**
 * love-app/tools/skins/minibosses/artilleryMech.mjs
 * #23 — Mecha de Artilharia (ARTILLERY_MECH) — MINIBOSS (Lote 5: Forja, Autômatos & Fogo Industrial)
 * Neo-Arcane / Gothic Ink overhaul (quadrupedal heavy siege gun carriage facing +X):
 * - Cohesive big-brother silhouette to SHOOTER (#21): riveted cobalt-steel plate, aged bronze
 *   fittings, dark forged iron hydraulics, and contained cold-plasma (normal) / ruby (enraged) optics
 * - 4 articulated hydraulic legs with diagonal walking stride (CHASE:0 vs CHASE:1) and wide
 *   anchored siege stance (SIEGE / BODY_SIEGE / WINDUP / STRIKE) with extended ground-anchor claws
 * - Beveled octagonal armored base hull (100% clipped ctx.clip() + INK re-stroke!), grated rear
 *   exhaust vents & central geared bronze turret ring socket at (0, 0)
 * - Split Chassis + 360° Live Turret support:
 *   - drawBody(e) renders ONLY the quadrupedal chassis + empty geared bronze turret ring
 *   - drawTurret(ctx, e, fc, flash) is replicated 1:1 in love-app/src/render/hordeRenderer.lua
 *     so barrels, optical dome, laser sight, muzzle blast, and 7-bolt TECH fan align perfectly at 360°
 * - Twin rotary-drum artillery barrels at y = -0.26 (UPPER) and y = +0.26 (LOWER), alternating recoil
 * - Upgrades Bestiary HD from static 1 frame (512px) -> animated 4 frames (1024px)
 *
 * Envelope guardrail: baseRadius=25, MB_CELL=256, prefScale=2.32, maxHalf=120 px (2.0689 R).
 * All pixels across all 11 frames (CHASE:0..1, WINDUP, STRIKE, RECOVERY, ENRAGED, ENRAGED_STRIKE,
 * SIEGE, BODY:0..1, BODY_SIEGE) stay strictly inside X ∈ [-1.52, +1.86], Y ∈ [-1.25, +1.25]
 * so scaleFactor=2.32 locks uniformly.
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

export const animationFrequency = Math.PI / 18;

const COBALT_STEEL = ['#679ec9', '#38638a', '#182d47'];
const STEEL_HI = ['#b2d4ed', '#6493ba', '#2c4d6e'];
const IRON_DARK = ['#4b5566', '#262d3a', '#10141c'];
const BRONZE = ['#d9b468', '#967130', '#4a3412'];
const COLD_PLASMA = ['#d6faff', '#45d9ff', '#0e7da8'];
const ENRAGED_PLASMA = ['#ffd6de', '#ff4757', '#8f0a20'];
const SMOKE = ['#727a8c', '#454b59', '#222630'];

function traceOctHull(c) {
  c.moveTo(-0.82, -0.34);
  c.lineTo(-0.48, -0.66);
  c.lineTo(0.44, -0.66);
  c.lineTo(0.76, -0.32);
  c.lineTo(0.76, 0.32);
  c.lineTo(0.44, 0.66);
  c.lineTo(-0.48, 0.66);
  c.lineTo(-0.82, 0.34);
  c.closePath();
}

function traceMantlet(c) {
  c.moveTo(-0.54, -0.30);
  c.lineTo(-0.34, -0.52);
  c.lineTo(0.28, -0.52);
  c.lineTo(0.48, -0.28);
  c.lineTo(0.48, 0.28);
  c.lineTo(0.28, 0.52);
  c.lineTo(-0.34, 0.52);
  c.lineTo(-0.54, 0.30);
  c.closePath();
}

function drawGearRing(ctx, cx, cy, outerR, innerR, teeth, brL, brM, brS, irS, flash) {
  ctx.beginPath();
  for (let i = 0; i < teeth * 2; i++) {
    const a = (i / (teeth * 2)) * Math.PI * 2;
    const r = (i % 2 === 0) ? outerR : outerR - 0.055;
    const px = cx + Math.cos(a) * r;
    const py = cy + Math.sin(a) * r;
    if (i === 0) ctx.moveTo(px, py);
    else ctx.lineTo(px, py);
  }
  ctx.closePath();
  ctx.fillStyle = makeLinearGrad(ctx, cx - outerR, cy - outerR, cx + outerR, cy + outerR, brL, brM, brS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.04;
  ctx.stroke();

  // Recessed socket ring
  ctx.beginPath();
  ctx.arc(cx, cy, innerR, 0, Math.PI * 2);
  ctx.fillStyle = flash ? '#cbd8e8' : '#141a24';
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.04;
  ctx.stroke();

  if (!flash) {
    // Inner bearing race & cross-brace detail for clean split-body silhouette
    ctx.beginPath();
    ctx.arc(cx, cy, innerR * 0.68, 0, Math.PI * 2);
    ctx.strokeStyle = '#334257';
    ctx.lineWidth = 0.03;
    ctx.stroke();
    inkLine(ctx, [[cx - innerR * 0.68, cy], [cx + innerR * 0.68, cy]], irS, 0.035);
    inkLine(ctx, [[cx, cy - innerR * 0.68], [cx, cy + innerR * 0.68]], irS, 0.035);
    ctx.beginPath();
    ctx.arc(cx, cy, 0.085, 0, Math.PI * 2);
    ctx.fillStyle = brM;
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.032;
    ctx.stroke();
  }
}

export function drawChassis(ctx, e, fc, flash) {
  const state = e.actionState || 'CHASE';
  const wind = state === 'WINDUP';
  const strike = state === 'STRIKE';
  const recovery = state === 'RECOVERY';
  const enraged = !!e.enraged;
  const siege = !!e.isSiegeMode || wind || strike;

  const phase = fc * animationFrequency;
  const walk = Math.cos(phase);
  const pulse = 0.5 + 0.5 * Math.sin(phase);

  const [stL, stM, stS] = flashRamp(flash, ...COBALT_STEEL);
  const [hiL] = flashRamp(flash, ...STEEL_HI);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [plL, plM, plS] = flashRamp(flash, ...(enraged ? ENRAGED_PLASMA : COLD_PLASMA));

  // 1. Four articulated hydraulic legs with diagonal gait & siege ground-anchor claws
  for (const ySide of [-1, 1]) {
    for (const side of [-1, 1]) {
      const diag = side * ySide;
      const strideX = (siege || recovery) ? 0 : diag * walk * 0.14;
      const strideY = (siege || recovery) ? 0 : diag * walk * 0.05;

      const hipX = side * (siege ? 0.50 : 0.46);
      const hipY = ySide * (siege ? 0.42 : 0.39);
      const kneeX = side * (siege ? 0.86 : 0.78) + strideX * 0.5;
      const kneeY = ySide * (siege ? 0.72 : 0.64) + strideY * 0.5;
      const footX = side * (siege ? 1.16 : 0.98) + strideX;
      const footY = ySide * (siege ? 0.94 : 0.80) + strideY;

      // Armored cobalt-steel femur plate
      const dx = kneeX - hipX;
      const dy = kneeY - hipY;
      const flen = Math.hypot(dx, dy) || 1;
      const nx = (-dy / flen) * 0.11;
      const ny = (dx / flen) * 0.11;
      shadedPoly(
        ctx,
        [
          [hipX + nx, hipY + ny],
          [kneeX + nx * 0.85, kneeY + ny * 0.85],
          [kneeX - nx * 0.85, kneeY - ny * 0.85],
          [hipX - nx, hipY - ny],
        ],
        ySide < 0 ? stL : stM, stM, stS, INK, 0.044
      );

      // Hydraulic steel piston rod parallel to femur
      if (!flash) {
        inkLine(
          ctx,
          [[hipX - nx * 0.45, hipY - ny * 0.45], [kneeX - nx * 0.4, kneeY - ny * 0.4]],
          '#a6bdd4', 0.032
        );
      }

      // Lower iron strut connecting knee -> anchor foot
      const lx = footX - kneeX;
      const ly = footY - kneeY;
      const llen = Math.hypot(lx, ly) || 1;
      const lnx = (-ly / llen) * 0.095;
      const lny = (lx / llen) * 0.095;
      shadedPoly(
        ctx,
        [
          [kneeX + lnx, kneeY + lny],
          [footX + lnx * 0.9, footY + lny * 0.9],
          [footX - lnx * 0.9, footY - lny * 0.9],
          [kneeX - lnx, kneeY - lny],
        ],
        irL, irM, irS, INK, 0.044
      );

      // Beveled iron foot pad
      const fx0 = footX - 0.17;
      const fx1 = footX + 0.17;
      const fy0 = footY - 0.11;
      const fy1 = footY + 0.11;
      shadedPoly(
        ctx,
        [[fx0, fy0 + 0.03], [fx0 + 0.05, fy0], [fx1 - 0.05, fy0], [fx1, fy0 + 0.03], [fx1, fy1 - 0.03], [fx1 - 0.05, fy1], [fx0 + 0.05, fy1], [fx0, fy1 - 0.03]],
        ySide < 0 ? irL : irM, irM, '#0a0d14', INK, 0.044
      );

      // Extended ground-anchor claws in SIEGE mode (clear visual readout!)
      if (siege) {
        const clawX = footX + side * 0.22;
        const clawY = footY + ySide * 0.16;
        shadedPoly(
          ctx,
          [[footX + side * 0.08, footY - ySide * 0.04], [clawX, clawY], [footX - side * 0.02, footY + ySide * 0.10]],
          brL, brM, brS, INK, 0.036
        );
        // Bronze locking collar over hip strut
        poly(
          ctx,
          [[kneeX - 0.05, kneeY - 0.13], [kneeX + 0.05, kneeY - 0.13], [kneeX + 0.06, kneeY + 0.13], [kneeX - 0.06, kneeY + 0.13]],
          brM, INK, 0.032
        );
      }

      // Riveted bronze knee joint
      ctx.beginPath();
      ctx.arc(kneeX, kneeY, 0.105, 0, Math.PI * 2);
      ctx.fillStyle = makeLinearGrad(ctx, kneeX - 0.1, kneeY - 0.1, kneeX + 0.1, kneeY + 0.1, brL, brM, brS);
      ctx.fill();
      ctx.strokeStyle = INK;
      ctx.lineWidth = 0.04;
      ctx.stroke();
      if (!flash) metalRivet(ctx, kneeX, kneeY, 0.03, hiL);
    }
  }

  // 2. Beveled octagonal armored base hull (100% clipped!)
  pathFillStroke(ctx, traceOctHull, makeLinearGrad(ctx, -0.82, -0.66, 0.76, 0.66, stL, stM, stS), null, 0);

  ctx.save();
  ctx.beginPath();
  traceOctHull(ctx);
  ctx.clip();

  if (!flash) {
    // Cool lower-right shadow plane
    poly(ctx, [[-0.82, 0.14], [0.76, 0.14], [0.76, 0.66], [-0.82, 0.66]], 'rgba(10, 18, 34, 0.42)', null, 0);
    // Top-left specular armor bevel
    poly(ctx, [[-0.82, -0.34], [-0.48, -0.66], [0.44, -0.66], [0.50, -0.52], [-0.42, -0.52], [-0.66, -0.26]], 'rgba(186, 222, 248, 0.28)', null, 0);
    // Forward dark glacis trim
    poly(ctx, [[0.54, -0.66], [0.78, -0.32], [0.78, 0.32], [0.54, 0.66], [0.46, 0.66], [0.66, 0.30], [0.66, -0.30], [0.46, -0.66]], 'rgba(16, 26, 44, 0.42)', null, 0);
    // Panel seam lines
    inkLine(ctx, [[-0.64, -0.44], [0.56, -0.44]], INK_SOFT, 0.028);
    inkLine(ctx, [[-0.64, 0.44], [0.56, 0.44]], INK_SOFT, 0.028);
    inkLine(ctx, [[-0.46, -0.66], [-0.46, 0.66]], INK_SOFT, 0.024);
    inkLine(ctx, [[0.42, -0.66], [0.42, 0.66]], INK_SOFT, 0.024);

    // Rear twin grated exhaust vents (subtle plasma/crimson glow unless recovering)
    for (const vy of [-0.30, 0.14]) {
      poly(ctx, [[-0.78, vy], [-0.56, vy], [-0.56, vy + 0.16], [-0.78, vy + 0.16]], '#131924', INK, 0.03);
      const glowA = recovery ? 0.15 : (siege || enraged ? (0.7 + pulse * 0.25) : (0.35 + pulse * 0.2));
      ctx.fillStyle = enraged
        ? `rgba(255, 71, 87, ${glowA})`
        : `rgba(69, 217, 255, ${glowA})`;
      ctx.fillRect(-0.74, vy + 0.03, 0.14, 0.10);
      inkLine(ctx, [[-0.67, vy], [-0.67, vy + 0.16]], INK, 0.024);
    }

    // Enraged crimson energy fissures along hull seam corners
    if (enraged) {
      inkLine(ctx, [[0.22, -0.64], [0.36, -0.44], [0.56, -0.36]], plM, 0.042);
      inkLine(ctx, [[0.22, 0.64], [0.36, 0.44], [0.56, 0.36]], plM, 0.042);
      inkLine(ctx, [[0.22, -0.64], [0.36, -0.44], [0.56, -0.36]], plL, 0.018);
      inkLine(ctx, [[0.22, 0.64], [0.36, 0.44], [0.56, 0.36]], plL, 0.018);
    }

    // Corner bronze armor rivets
    for (const [rx, ry] of [[-0.40, -0.56], [0.34, -0.56], [-0.40, 0.56], [0.34, 0.56], [0.60, -0.24], [0.60, 0.24]]) {
      metalRivet(ctx, rx, ry, 0.032, hiL);
    }
  }

  ctx.restore();
  pathFillStroke(ctx, traceOctHull, null, INK, 0.052);

  // 3. Central geared bronze turret ring socket at (0, 0)
  drawGearRing(ctx, 0, 0, 0.44, 0.33, 12, brL, brM, brS, irS, flash);
}

export function drawTurret(ctx, e, fc, flash) {
  const state = e.actionState || 'CHASE';
  const wind = state === 'WINDUP';
  const strike = state === 'STRIKE';
  const recovery = state === 'RECOVERY';
  const enraged = !!e.enraged;
  const activeBarrel = e.lastFiredBarrel || 'UPPER';

  const phase = fc * animationFrequency;
  const pulse = 0.5 + 0.5 * Math.sin(phase);
  const drumSpin = ((fc || 0) * 0.14) % 1;

  const [stL, stM, stS] = flashRamp(flash, ...COBALT_STEEL);
  const [hiL] = flashRamp(flash, ...STEEL_HI);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [plL, plM, plS] = flashRamp(flash, ...(enraged ? ENRAGED_PLASMA : COLD_PLASMA));
  const [smL, smM, smS] = flashRamp(flash, ...SMOKE);

  // 1. Rear counterweight bustle & twin cooling exhausts
  shadedPoly(
    ctx,
    [[-0.72, -0.34], [-0.52, -0.46], [-0.22, -0.46], [-0.22, 0.46], [-0.52, 0.46], [-0.72, 0.34]],
    irL, irM, irS, INK, 0.044
  );
  if (!flash) {
    // Bronze rear trim bar
    poly(ctx, [[-0.66, -0.30], [-0.58, -0.30], [-0.58, 0.30], [-0.66, 0.30]], brM, INK, 0.028);
    // Cooling grill slats
    for (const gy of [-0.24, -0.08, 0.08, 0.24]) {
      inkLine(ctx, [[-0.50, gy], [-0.30, gy]], INK, 0.032);
    }
  }

  // Inked cooling smoke puffs drifting from rear vents on RECOVERY
  if (recovery && !flash) {
    for (const pf of [
      { x: -0.88, y: -0.34, r: 0.13 },
      { x: -1.10, y: -0.48, r: 0.16 },
      { x: -0.86, y: 0.34, r: 0.11 },
    ]) {
      ctx.beginPath();
      ctx.arc(pf.x, pf.y, pf.r, 0, Math.PI * 2);
      ctx.fillStyle = makeLinearGrad(ctx, pf.x - pf.r, pf.y - pf.r, pf.x + pf.r, pf.y + pf.r, smL, smM, smS);
      ctx.fill();
      ctx.strokeStyle = INK;
      ctx.lineWidth = 0.034;
      ctx.stroke();
    }
  }

  // 2. Twin rotary-drum artillery barrels at y = -0.26 (UPPER) and y = +0.26 (LOWER)
  for (const [by, barrel] of [[-0.26, 'UPPER'], [0.26, 'LOWER']]) {
    const isFired = strike && activeBarrel === barrel;
    const recoil = isFired ? -0.14 : (wind ? -0.04 : 0);

    // Rotary drum housing (fluted dark iron cylinder + animated ribs)
    shadedPoly(
      ctx,
      [[0.10 + recoil, by - 0.145], [0.64 + recoil, by - 0.145], [0.64 + recoil, by + 0.145], [0.10 + recoil, by + 0.145]],
      irL, irM, irS, INK, 0.042
    );
    if (!flash) {
      // Three animated fluted ribs simulating drum rotation
      for (let r = 0; r < 3; r++) {
        const off = (((r / 3) + drumSpin) % 1) * 2 - 1; // [-1, 1]
        const ry = by + off * 0.105;
        inkLine(ctx, [[0.14 + recoil, ry], [0.60 + recoil, ry]], off < 0 ? '#7888a0' : '#0e121a', 0.026);
      }
      // Bronze clamping band around front of drum
      poly(
        ctx,
        [[0.52 + recoil, by - 0.155], [0.64 + recoil, by - 0.155], [0.64 + recoil, by + 0.155], [0.52 + recoil, by + 0.155]],
        brM, INK, 0.034
      );
      inkLine(ctx, [[0.54 + recoil, by - 0.125], [0.62 + recoil, by - 0.125]], brL, 0.022);
    }

    // Perforated cobalt-steel barrel jacket + central thermal plasma rail
    shadedPoly(
      ctx,
      [[0.60 + recoil, by - 0.115], [1.24 + recoil, by - 0.115], [1.24 + recoil, by + 0.115], [0.60 + recoil, by + 0.115]],
      stL, stM, stS, INK, 0.042
    );
    if (!flash) {
      // Cooling plasma rail slot
      const slotCol = recovery ? '#2a364a' : (wind || strike || enraged ? plL : plM);
      poly(
        ctx,
        [[0.68 + recoil, by - 0.036], [1.14 + recoil, by - 0.036], [1.14 + recoil, by + 0.036], [0.68 + recoil, by + 0.036]],
        recovery ? '#2a364a' : plS, INK, 0.022
      );
      inkLine(ctx, [[0.71 + recoil, by], [1.11 + recoil, by]], slotCol, wind || strike ? 0.042 : 0.030);
    }

    // Flanged bronze + dark-iron muzzle brake
    shadedPoly(
      ctx,
      [[1.18 + recoil, by - 0.145], [1.48 + recoil, by - 0.155], [1.48 + recoil, by + 0.155], [1.18 + recoil, by + 0.145]],
      brL, brM, brS, INK, 0.042
    );
    poly(
      ctx,
      [[1.36 + recoil, by - 0.15], [1.48 + recoil, by - 0.155], [1.48 + recoil, by + 0.155], [1.36 + recoil, by + 0.15]],
      irM, INK, 0.038
    );
    if (!flash) {
      // Chamfered muzzle brake recoil vents
      inkLine(ctx, [[1.26 + recoil, by - 0.11], [1.26 + recoil, by + 0.11]], INK, 0.03);
      inkLine(ctx, [[1.45 + recoil, by - 0.08], [1.45 + recoil, by + 0.08]], recovery ? '#090b10' : plM, 0.04);
    }

    // Baked muzzle feedback for full frames
    if (!flash) {
      if (wind) {
        poly(
          ctx,
          [[1.46 + recoil, by - 0.07], [1.66 + recoil, by], [1.46 + recoil, by + 0.07]],
          plM, null, 0
        );
        poly(
          ctx,
          [[1.46 + recoil, by - 0.035], [1.58 + recoil, by], [1.46 + recoil, by + 0.035]],
          plL, null, 0
        );
      } else if (isFired) {
        const bx = 1.44 + recoil;
        // Sharp 3-point Neo-Arcane muzzle blast staying <= 1.82
        poly(
          ctx,
          [[bx, by - 0.09], [bx + 0.24, by - 0.18], [bx + 0.18, by - 0.05], [bx + 0.48, by], [bx + 0.18, by + 0.05], [bx + 0.24, by + 0.18], [bx, by + 0.09]],
          plM, null, 0
        );
        poly(
          ctx,
          [[bx, by - 0.048], [bx + 0.30, by], [bx, by + 0.048]],
          '#ffffff', null, 0
        );
      }
    }
  }

  // 3. Beveled cobalt-steel turret mantlet (100% clipped!)
  pathFillStroke(ctx, traceMantlet, makeLinearGrad(ctx, -0.54, -0.52, 0.48, 0.52, stL, stM, stS), null, 0);

  ctx.save();
  ctx.beginPath();
  traceMantlet(ctx);
  ctx.clip();

  if (!flash) {
    // Cool lower shadow plane
    poly(ctx, [[-0.54, 0.10], [0.48, 0.10], [0.48, 0.52], [-0.54, 0.52]], 'rgba(10, 18, 34, 0.40)', null, 0);
    // Crisp top-left specular bevel
    poly(ctx, [[-0.54, -0.30], [-0.34, -0.52], [0.28, -0.52], [0.34, -0.38], [-0.28, -0.38], [-0.42, -0.22]], 'rgba(186, 222, 248, 0.32)', null, 0);
    // Riveted bronze cheek plates
    for (const cy of [-0.40, 0.26]) {
      poly(ctx, [[0.14, cy], [0.48, cy], [0.48, cy + 0.14], [0.14, cy + 0.14]], brM, INK, 0.028);
    }
    // Panel seam
    inkLine(ctx, [[-0.36, -0.52], [-0.36, 0.52]], INK_SOFT, 0.026);
    inkLine(ctx, [[0.14, -0.52], [0.14, 0.52]], INK_SOFT, 0.026);
    // Corner rivets
    for (const [rx, ry] of [[-0.26, -0.38], [0.06, -0.40], [-0.26, 0.38], [0.06, 0.40]]) {
      metalRivet(ctx, rx, ry, 0.03, hiL);
    }
    if (enraged) {
      inkLine(ctx, [[-0.44, -0.18], [-0.24, -0.30]], plM, 0.038);
      inkLine(ctx, [[-0.44, 0.18], [-0.24, 0.30]], plM, 0.038);
    }
  }

  ctx.restore();
  pathFillStroke(ctx, traceMantlet, null, INK, 0.05);

  // 4. Central armored optical sensor dome at (-0.08, 0)
  const ox = -0.08;
  const oy = 0;
  ctx.beginPath();
  ctx.arc(ox, oy, 0.21, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, ox - 0.2, oy - 0.2, ox + 0.2, oy + 0.2, brL, brM, brS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.042;
  ctx.stroke();

  ctx.beginPath();
  ctx.arc(ox, oy, 0.14, 0, Math.PI * 2);
  ctx.fillStyle = flash ? '#eef6ff' : '#101622';
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.028;
  ctx.stroke();

  if (!flash) {
    const lensR = recovery ? 0.08 : (wind || strike ? 0.115 : (0.095 + pulse * 0.012));
    ctx.beginPath();
    ctx.arc(ox, oy, lensR, 0, Math.PI * 2);
    ctx.fillStyle = recovery ? '#3b4a5e' : (wind || strike ? '#ffffff' : plM);
    ctx.fill();
    if (!recovery) {
      ctx.beginPath();
      ctx.arc(ox, oy, lensR * 0.65, 0, Math.PI * 2);
      ctx.fillStyle = wind || strike ? plL : plM;
      ctx.fill();
      ctx.beginPath();
      ctx.arc(ox - 0.03, oy - 0.03, 0.028, 0, Math.PI * 2);
      ctx.fillStyle = '#ffffff';
      ctx.fill();
    }
  }

  // 5. Short dashed targeting sightline stub on baked WINDUP pose (stays <= 1.80)
  if (wind && !flash) {
    inkLine(ctx, [[1.50, 0], [1.62, 0]], plL, 0.04);
    inkLine(ctx, [[1.68, 0], [1.80, 0]], plM, 0.036);
  }
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  beginSkin(ctx, e);
  drawChassis(ctx, e, fc, flash);
  drawTurret(ctx, e, fc, flash);
  endSkin(ctx);
}

export function drawBody(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  beginSkin(ctx, e);
  drawChassis(ctx, e, fc, flash);
  endSkin(ctx);
}

export function drawDying(e, t) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, t * 4);
  ctx.scale(1 + t * 0.04, Math.max(0.2, 1 - t * 0.45));
  draw(e);
  ctx.restore();
}
