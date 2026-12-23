/**
 * love-app/tools/skins/enemies/shooter.mjs
 * #21 — Autômato Artilheiro (SHOOTER) — Lote 5: Forja, Autômatos & Fogo Industrial
 * Neo-Arcane / Gothic Ink overhaul (imperial walking gun carriage facing +X):
 * - Articulated bipedal hydraulic legs with riveted bronze knees, steel piston rods & heavy anchor feet
 * - Beveled cobalt-steel octagonal hull (100% clipped ctx.clip() + INK re-stroke!), grated rear exhaust
 *   smokestack & caged cold-plasma core window (azure-cyan idle -> overheated crimson when charging)
 * - Symmetric 360° rotating ballistic cannon replicated 1:1 in love-app/src/render/hordeRenderer.lua:577!
 *   - Riveted octagonal turret cradle with central bronze gear pivot at (0, 0)
 *   - Dual-bevel precision barrel with twin symmetric cooling plasma coils
 *   - Flanged iron muzzle brake with bronze ring & dark/glowing bore
 * - Fixes legacy WINDUP baker bug (driven by combatState === 'WINDUP' as well as shootTimer > 85)
 *
 * Envelope guardrail: baseRadius=14, MOB_CELL=160, prefScale=2.7143, maxHalf=72 px (1.8947 R).
 * All pixels across all 13 frames (CHASE:0..5, WINDUP:0, BODY:0..5) stay strictly inside
 * X ∈ [-1.20, +1.80], Y ∈ [-1.25, +1.15] so scaleFactor=2.7143 locks uniformly.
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

const COBALT_STEEL = ['#679ec9', '#38638a', '#182d47'];
const STEEL_HI = ['#b2d4ed', '#6493ba', '#2c4d6e'];
const IRON_DARK = ['#4b5566', '#262d3a', '#10141c'];
const BRONZE = ['#d9b468', '#967130', '#4a3412'];
const COLD_PLASMA = ['#bff6ff', '#45d9ff', '#0e7da8'];
const OVERHEAT = ['#fff0b8', '#ff5944', '#a81818'];

function traceHull(c) {
  c.moveTo(-0.76, -0.44);
  c.lineTo(-0.44, -0.74);
  c.lineTo(0.36, -0.74);
  c.lineTo(0.68, -0.40);
  c.lineTo(0.64, 0.20);
  c.lineTo(0.46, 0.46);
  c.lineTo(-0.52, 0.46);
  c.lineTo(-0.78, 0.16);
  c.closePath();
}

function drawChassis(ctx, walk, charging, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...COBALT_STEEL);
  const [hiL] = flashRamp(flash, ...STEEL_HI);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [plL, plM, plS] = flashRamp(flash, ...(charging ? OVERHEAT : COLD_PLASMA));

  const crouch = charging ? 0.04 : 0;

  // 1. Grated rear exhaust smokestack
  shadedPoly(ctx, [[-0.68, -0.44 + crouch], [-0.74, -1.08 + crouch], [-0.46, -1.08 + crouch], [-0.36, -0.48 + crouch]], irL, irM, irS, INK, 0.048);
  shadedPoly(ctx, [[-0.78, -1.12 + crouch], [-0.42, -1.12 + crouch], [-0.42, -1.00 + crouch], [-0.78, -1.00 + crouch]], brL, brM, brS, INK, 0.04);
  if (!flash) {
    inkLine(ctx, [[-0.68, -0.84 + crouch], [-0.46, -0.84 + crouch]], INK, 0.03);
    inkLine(ctx, [[-0.66, -0.72 + crouch], [-0.44, -0.72 + crouch]], INK, 0.03);
    inkLine(ctx, [[-0.64, -0.94 + crouch], [-0.48, -0.94 + crouch]], 'rgba(182, 206, 232, 0.35)', 0.02);
  }

  // 2. Articulated bipedal hydraulic legs with riveted bronze knees & heavy anchor feet
  for (const side of [-1, 1]) {
    const stride = charging ? 0 : side * walk * 0.11;
    const kneeX = side * 0.62 + stride * 0.45;
    const kneeY = 0.56 + crouch * 0.5;
    const ankleX = side * 0.72 + stride;
    const footY = 0.96;

    // Upper armored thigh strut
    shadedPoly(
      ctx,
      [[side * 0.28, 0.26 + crouch], [side * 0.48, 0.24 + crouch], [kneeX + side * 0.11, kneeY], [kneeX - side * 0.10, kneeY + 0.02]],
      side < 0 ? stL : stM, stM, stS, INK, 0.048
    );

    // Lower shin strut + bright hydraulic piston rod
    shadedPoly(
      ctx,
      [[kneeX - 0.08, kneeY], [kneeX + 0.08, kneeY], [ankleX + 0.09, footY - 0.08], [ankleX - 0.09, footY - 0.08]],
      irL, irM, irS, INK, 0.046
    );
    if (!flash) {
      inkLine(ctx, [[side * 0.40, 0.34 + crouch], [ankleX - side * 0.06, footY - 0.12]], '#9fb4c9', 0.028);
    }

    // Heavy iron anchor foot
    shadedPoly(
      ctx,
      [[ankleX - side * 0.26, footY - 0.12], [ankleX + side * 0.16, footY - 0.16], [ankleX + side * 0.32, footY + 0.06], [ankleX - side * 0.26, footY + 0.06]],
      side < 0 ? irL : irM, irM, '#0a0d14', INK, 0.048
    );

    // Circular bronze knee joint
    ctx.beginPath();
    ctx.arc(kneeX, kneeY, 0.11, 0, Math.PI * 2);
    ctx.fillStyle = makeLinearGrad(ctx, kneeX - 0.1, kneeY - 0.1, kneeX + 0.1, kneeY + 0.1, brL, brM, brS);
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.042;
    ctx.stroke();
    if (!flash) metalRivet(ctx, kneeX, kneeY, 0.032, hiL);
  }

  // 3. Beveled octagonal cobalt-steel armored hull (100% clipped!)
  ctx.save();
  ctx.translate(0, crouch);

  pathFillStroke(ctx, traceHull, makeLinearGrad(ctx, -0.76, -0.74, 0.66, 0.46, stL, stM, stS), null, 0);

  ctx.save();
  ctx.beginPath();
  traceHull(ctx);
  ctx.clip();

  if (!flash) {
    // Cool right shadow facet
    poly(ctx, [[0.06, -0.78], [0.74, -0.78], [0.74, 0.50], [0.06, 0.50]], 'rgba(12, 20, 36, 0.34)', null, 0);
    // Lower dark iron skirt band
    shadedPoly(ctx, [[-0.82, 0.20], [0.72, 0.20], [0.72, 0.50], [-0.82, 0.50]], irL, irM, irS, INK_SOFT, 0.026);
    // Top-left bevel highlight
    inkLine(ctx, [[-0.70, -0.40], [-0.42, -0.68], [0.34, -0.68]], 'rgba(196, 224, 246, 0.48)', 0.026);
    // 4 corner rivets
    metalRivet(ctx, -0.62, -0.34, 0.028, hiL);
    metalRivet(ctx, 0.48, -0.34, 0.028, hiL);
    metalRivet(ctx, -0.46, 0.34, 0.028, brL);
    metalRivet(ctx, 0.36, 0.34, 0.028, brL);
  }

  // Caged cold-plasma core chamber (signature lore detail!)
  shadedPoly(ctx, [[-0.54, -0.58], [-0.14, -0.58], [-0.14, -0.26], [-0.54, -0.26]], brL, brM, brS, INK, 0.03);
  poly(ctx, [[-0.48, -0.52], [-0.20, -0.52], [-0.20, -0.32], [-0.48, -0.32]], makeLinearGrad(ctx, -0.48, -0.52, -0.20, -0.32, plL, plM, plS), INK, 0.022);
  if (!flash) {
    // Protective iron cage bars over plasma crystal
    inkLine(ctx, [[-0.39, -0.52], [-0.39, -0.32]], INK, 0.026);
    inkLine(ctx, [[-0.29, -0.52], [-0.29, -0.32]], INK, 0.026);
  }

  ctx.restore();
  pathFillStroke(ctx, traceHull, null, INK, 0.056);

  // Central bronze turret ring socket (anchors the live 360° cannon cleanly at any angle!)
  ctx.beginPath();
  ctx.arc(0, 0, 0.43, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, -0.40, -0.40, 0.40, 0.40, brL, brM, brS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.044;
  ctx.stroke();

  ctx.beginPath();
  ctx.arc(0, 0, 0.28, 0, Math.PI * 2);
  ctx.fillStyle = flash ? '#eef6ff' : '#121a28';
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.03;
  ctx.stroke();

  ctx.restore();
}

function drawCannon(ctx, charging, burst, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...COBALT_STEEL);
  const [hiL] = flashRamp(flash, ...STEEL_HI);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [plL, plM, plS] = flashRamp(flash, ...(charging || burst ? OVERHEAT : COLD_PLASMA));

  const recoil = burst ? -0.12 : (charging ? -0.05 : 0);
  const muzzle = 1.62 + recoil;

  ctx.save();
  if (charging) {
    ctx.translate(0, 0.04);
  }

  // Symmetric dual-bevel precision barrel (rotates cleanly 360° around y=0!)
  shadedPoly(ctx, [[0.18 + recoil, -0.21], [muzzle - 0.16, -0.19], [muzzle - 0.16, 0.0], [0.18 + recoil, 0.0]], stL, stM, stM, INK, 0.048);
  shadedPoly(ctx, [[0.18 + recoil, 0.0], [muzzle - 0.16, 0.0], [muzzle - 0.16, 0.19], [0.18 + recoil, 0.21]], stM, stS, '#101d30', INK, 0.048);

  // Twin symmetric cooling plasma coils along top & bottom barrel flanks
  for (const side of [-1, 1]) {
    poly(
      ctx,
      [[0.36 + recoil, side * 0.24], [1.14 + recoil, side * 0.22], [1.14 + recoil, side * 0.13], [0.36 + recoil, side * 0.13]],
      makeLinearGrad(ctx, 0.36 + recoil, 0, 1.14 + recoil, 0, plS, plM, plL),
      INK,
      0.03
    );
    if (!flash) {
      for (const sx of [0.56, 0.78, 0.98]) {
        inkLine(ctx, [[sx + recoil, side * 0.13], [sx + recoil, side * 0.23]], INK, 0.024);
      }
    }
  }

  // Bronze muzzle collar & flanged dark iron muzzle brake
  shadedPoly(ctx, [[muzzle - 0.24, -0.28], [muzzle - 0.10, -0.28], [muzzle - 0.10, 0.28], [muzzle - 0.24, 0.28]], brL, brM, brS, INK, 0.042);
  shadedPoly(ctx, [[muzzle - 0.12, -0.31], [muzzle + 0.10, -0.25], [muzzle + 0.10, 0.25], [muzzle - 0.12, 0.31]], irL, irM, irS, INK, 0.048);

  // Bore opening (dark idle, glowing ember when charging/firing)
  ctx.beginPath();
  ctx.ellipse(muzzle + 0.10, 0, 0.075, 0.18, 0, 0, Math.PI * 2);
  ctx.fillStyle = (charging || burst) ? plM : (flash ? '#ffffff' : '#080b12');
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.034;
  ctx.stroke();

  if (!flash && (charging || burst)) {
    ctx.beginPath();
    ctx.ellipse(muzzle + 0.10, 0, 0.04, 0.10, 0, 0, Math.PI * 2);
    ctx.fillStyle = plL;
    ctx.fill();
  }

  // Symmetric riveted octagonal turret cradle centered at (0, 0)
  shadedPoly(
    ctx,
    [[-0.42, -0.20], [-0.20, -0.40], [0.22, -0.38], [0.40, -0.18], [0.40, 0.18], [0.22, 0.38], [-0.20, 0.40], [-0.42, 0.20]],
    irL, stM, irS, INK, 0.052
  );
  // Top armor cap & central bronze gear cap
  shadedPoly(
    ctx,
    [[-0.28, -0.16], [-0.14, -0.28], [0.16, -0.26], [0.26, 0.0], [0.16, 0.26], [-0.14, 0.28], [-0.28, 0.16]],
    stL, stM, stS, INK_SOFT, 0.026
  );
  ctx.beginPath();
  ctx.arc(0, 0, 0.14, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, -0.12, -0.12, 0.12, 0.12, brL, brM, brS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.034;
  ctx.stroke();
  if (!flash) metalRivet(ctx, 0, 0, 0.042, hiL);

  // Subtle crisp charge arc in baked WINDUP pose (strictly <= 1.79; full 220px laser is live in Lua!)
  if (!flash && charging) {
    inkLine(ctx, [[muzzle + 0.16, -0.20], [muzzle + 0.24, 0.0], [muzzle + 0.16, 0.20]], plL, 0.032);
  }

  ctx.restore();
}

export const animationFrequency = 0.18;

function drawParts(e, body, cannon) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const burst = !dead && (e.burstRemaining || 0) > 0;
  const charging = !dead && !burst && ((e.shootTimer || 0) > 85 || e.combatState === 'WINDUP');
  const walk = dead ? 0 : Math.sin(fc * animationFrequency);

  beginSkin(ctx, e);
  if (body) drawChassis(ctx, walk, charging, flash);
  if (cannon) drawCannon(ctx, charging, burst, flash);
  endSkin(ctx);
}

export function draw(e) { drawParts(e, true, true); }
export function drawBody(e) { drawParts(e, true, false); }
export function drawLive(e) { drawParts(e, false, true); }
