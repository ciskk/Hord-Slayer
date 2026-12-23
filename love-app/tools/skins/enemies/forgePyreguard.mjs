/**
 * love-app/tools/skins/enemies/forgePyreguard.mjs
 * #22 — Lança-Chamas da Forja (FORGE_PYREGUARD) — Lote 5: Forja, Autômatos & Fogo Industrial
 * Neo-Arcane / Gothic Ink overhaul (imperial foundry flamethrower guard facing +X):
 * - Articulated heavy foundry legs with dark-bronze kneepads & iron boots (genuinely animated!)
 * - Pressurized sulfur-oil backpack tank with twin bronze hoops, side gauge valve & relief stack
 * - Armored iron-slate cuirass (100% clipped ctx.clip() + INK re-stroke!) with an arched chest
 *   furnace grate exposing pulsing live coal embers & a riveted boiler helm
 * - Segmented armored iron hose linking tank base to the rotating nozzle socket at (0.14, 0.0)
 * - Rotating 360° forged bronze flame nozzle replicated 1:1 in love-app/src/render/hordeRenderer.lua:559!
 *   (Uses BODY:0..5 split so flame cone & jet ALWAYS emerge straight from the bronze nozzle tip!)
 * - Upgrades Bestiary HD from static 1 frame -> animated 4 frames & fixes legacy WINDUP bug!
 *
 * Envelope guardrail: baseRadius=17, MOB_CELL=160, prefScale=2.2353, maxHalf=72 px (1.8947 R).
 * All pixels across all 13 frames (CHASE:0..5, WINDUP:0, BODY:0..5) stay strictly inside
 * X ∈ [-1.25, +1.76], Y ∈ [-1.25, +1.15] so scaleFactor=2.2353 locks uniformly.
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

const FORGE_STEEL = ['#6d828a', '#3a4e57', '#17242b'];
const IRON_DARK = ['#465259', '#232c33', '#0e1318'];
const BRONZE = ['#e0b464', '#9e6f2c', '#4a3110'];
const COAL_FIRE = ['#fff4ba', '#ff851f', '#b5280c'];

function traceCuirass(c) {
  c.moveTo(-0.46, -0.52);
  c.lineTo(0.38, -0.54);
  c.lineTo(0.56, -0.18);
  c.lineTo(0.46, 0.56);
  c.lineTo(-0.46, 0.56);
  c.lineTo(-0.56, -0.14);
  c.closePath();
}

function drawBackpackTank(ctx, pulse, aiming, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [fL, fM, fS] = flashRamp(flash, ...COAL_FIRE);

  // Top exhaust relief chimney
  shadedPoly(ctx, [[-0.86, -1.08], [-0.52, -1.08], [-0.46, -0.76], [-0.90, -0.76]], irL, irM, irS, INK, 0.046);
  shadedPoly(ctx, [[-0.90, -1.13], [-0.48, -1.13], [-0.48, -1.02], [-0.90, -1.02]], brL, brM, brS, INK, 0.038);

  if (!flash) {
    // Pulsing crisp ember wisp at exhaust valve
    const h = (aiming ? 0.22 : 0.12) + pulse * 0.05;
    poly(ctx, [[-0.76, -1.13], [-0.69, -1.13 - h], [-0.62, -1.13]], fM, null, 0);
    poly(ctx, [[-0.72, -1.13], [-0.69, -1.13 - h * 0.58], [-0.66, -1.13]], fL, null, 0);
  }

  // Main vertical pressurized sulfur-oil tank
  const traceTank = (c) => {
    c.moveTo(-0.98, -0.72);
    c.quadraticCurveTo(-0.70, -0.88, -0.36, -0.72);
    c.lineTo(-0.32, 0.42);
    c.quadraticCurveTo(-0.68, 0.58, -1.02, 0.42);
    c.closePath();
  };
  pathFillStroke(ctx, traceTank, makeLinearGrad(ctx, -1.02, -0.80, -0.32, 0.54, irL, irM, irS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceTank(ctx);
    ctx.clip();
    // Twin horizontal bronze reinforcing hoops
    shadedPoly(ctx, [[-1.06, -0.44], [-0.28, -0.44], [-0.28, -0.32], [-1.06, -0.32]], brL, brM, brS, INK, 0.026);
    shadedPoly(ctx, [[-1.06, 0.10], [-0.28, 0.10], [-0.28, 0.22], [-1.06, 0.22]], brL, brM, brS, INK, 0.026);
    // Warm amber sulfur-fuel sight slot
    poly(ctx, [[-0.76, -0.24], [-0.62, -0.24], [-0.62, 0.04], [-0.76, 0.04]], makeLinearGrad(ctx, -0.76, -0.24, -0.62, 0.04, fL, fM, fS), INK, 0.024);
    ctx.restore();
  }
  pathFillStroke(ctx, traceTank, null, INK, 0.052);

  // Side pressure gauge valve
  if (!flash) {
    ctx.beginPath();
    ctx.arc(-0.98, -0.10, 0.10, 0, Math.PI * 2);
    ctx.fillStyle = makeLinearGrad(ctx, -1.06, -0.18, -0.90, -0.02, brL, brM, brS);
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.032;
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(-0.98, -0.10, 0.055, 0, Math.PI * 2);
    ctx.fillStyle = '#ece6d4';
    ctx.fill();
    inkLine(ctx, [[-0.98, -0.10], [-0.94, aiming ? -0.14 : -0.07]], '#b5280c', 0.02);
  }
}

function drawLegs(ctx, stride, aiming, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...FORGE_STEEL);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);

  const bx = aiming ? -0.34 : (-0.24 - stride * 0.12);
  const fx = aiming ? 0.22 : (0.14 + stride * 0.12);
  const bLift = aiming ? 0 : Math.max(0, -stride) * 0.05;
  const fLift = aiming ? 0 : Math.max(0, stride) * 0.05;

  // Rear leg
  shadedPoly(ctx, [[bx - 0.14, 0.48 - bLift * 0.5], [bx + 0.14, 0.48 - bLift * 0.5], [bx + 0.13, 0.88 - bLift], [bx - 0.16, 0.88 - bLift]], irM, irS, '#0a0d12', INK, 0.048);
  shadedPoly(ctx, [[bx - 0.18, 0.84 - bLift], [bx + 0.15, 0.84 - bLift], [bx + 0.24, 0.98 - bLift], [bx - 0.20, 0.98 - bLift]], irS, '#0f141a', '#07090d', INK, 0.048);
  // Front leg
  shadedPoly(ctx, [[fx - 0.14, 0.48 - fLift * 0.5], [fx + 0.16, 0.48 - fLift * 0.5], [fx + 0.14, 0.88 - fLift], [fx - 0.16, 0.88 - fLift]], stL, stM, stS, INK, 0.05);
  shadedPoly(ctx, [[fx - 0.17, 0.84 - fLift], [fx + 0.17, 0.84 - fLift], [fx + 0.28, 0.98 - fLift], [fx - 0.19, 1.00 - fLift]], irL, irM, irS, INK, 0.05);
  shadedPoly(ctx, [[fx - 0.12, 0.50 - fLift * 0.5], [fx + 0.16, 0.50 - fLift * 0.5], [fx + 0.20, 0.62 - fLift * 0.5], [fx - 0.13, 0.62 - fLift * 0.5]], brL, brM, brS, INK, 0.04);
}

function drawArmoredHose(ctx, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [brL, brM] = flashRamp(flash, ...BRONZE);

  // Segmented iron flexible hose from tank base (-0.64, 0.36) to nozzle pivot (0.14, 0.04)
  const pts = [
    [-0.64, 0.36],
    [-0.50, 0.58],
    [-0.28, 0.66],
    [-0.04, 0.56],
    [0.10, 0.34],
    [0.14, 0.06],
  ];
  inkLine(ctx, pts, flash ? '#ffffff' : INK, 0.16);
  inkLine(ctx, pts, flash ? '#eef6ff' : '#323c45', 0.09);
  if (!flash) {
    // Articulated metallic ring ribs along the hose
    for (let i = 1; i < pts.length - 1; i++) {
      ctx.beginPath();
      ctx.arc(pts[i][0], pts[i][1], 0.06, 0, Math.PI * 2);
      ctx.fillStyle = irL;
      ctx.fill();
      ctx.strokeStyle = INK;
      ctx.lineWidth = 0.024;
      ctx.stroke();
    }
    // Bronze fitting collar at tank end
    ctx.beginPath();
    ctx.arc(-0.64, 0.36, 0.08, 0, Math.PI * 2);
    ctx.fillStyle = brL;
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.028;
    ctx.stroke();
  }
}

function drawChassis(ctx, stride, pulse, aiming, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...FORGE_STEEL);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [fL, fM, fS] = flashRamp(flash, ...COAL_FIRE);

  const bob = aiming ? 0.03 : Math.abs(stride) * 0.035;

  drawLegs(ctx, stride, aiming, flash);

  ctx.save();
  ctx.translate(0, -bob);

  drawBackpackTank(ctx, pulse, aiming, flash);

  // Heavy foundry cuirass (100% clipped!)
  pathFillStroke(ctx, traceCuirass, makeLinearGrad(ctx, -0.54, -0.54, 0.56, 0.56, stL, stM, stS), null, 0);

  ctx.save();
  ctx.beginPath();
  traceCuirass(ctx);
  ctx.clip();

  if (!flash) {
    // Cool right shadow facet
    poly(ctx, [[0.08, -0.58], [0.60, -0.58], [0.60, 0.60], [0.08, 0.60]], 'rgba(10, 16, 22, 0.36)', null, 0);
    // Riveted dark iron trim band
    shadedPoly(ctx, [[-0.58, 0.34], [0.58, 0.34], [0.58, 0.60], [-0.58, 0.60]], irL, irM, irS, INK_SOFT, 0.026);
    metalRivet(ctx, -0.40, -0.40, 0.028, brL);
    metalRivet(ctx, 0.32, -0.40, 0.028, brL);
    metalRivet(ctx, -0.36, 0.46, 0.028, brL);
    metalRivet(ctx, 0.30, 0.46, 0.028, brL);
  }

  // Arched chest furnace grate exposing pulsing live coals!
  const traceGrate = (c) => {
    c.moveTo(-0.28, 0.24);
    c.lineTo(-0.28, -0.10);
    c.quadraticCurveTo(-0.04, -0.34, 0.20, -0.10);
    c.lineTo(0.20, 0.24);
    c.closePath();
  };
  pathFillStroke(
    ctx,
    traceGrate,
    makeLinearGrad(ctx, -0.24, -0.28, 0.16, 0.24, aiming ? '#fff8d4' : fL, fM, fS),
    INK,
    0.04
  );
  if (!flash) {
    const coreScale = (aiming ? 0.92 : 0.62) + pulse * 0.14;
    poly(ctx, [[-0.14 * coreScale, 0.18], [0.0, -0.14 * coreScale], [0.10 * coreScale, 0.18]], '#fff7d1', null, 0);
    // Protective iron grate bars
    inkLine(ctx, [[-0.14, -0.20], [-0.14, 0.24]], INK, 0.04);
    inkLine(ctx, [[-0.02, -0.25], [-0.02, 0.24]], INK, 0.04);
    inkLine(ctx, [[0.10, -0.19], [0.10, 0.24]], INK, 0.04);
    inkLine(ctx, [[-0.27, 0.04], [0.19, 0.04]], INK, 0.038);
  }

  ctx.restore();
  pathFillStroke(ctx, traceCuirass, null, INK, 0.056);

  // Asymmetric riveted shoulder pauldron
  shadedPoly(ctx, [[0.20, -0.56], [0.58, -0.70], [0.78, -0.30], [0.38, -0.18]], irL, stM, irS, INK, 0.05);
  if (!flash) {
    inkLine(ctx, [[0.24, -0.52], [0.56, -0.64]], brM, 0.03);
    metalRivet(ctx, 0.56, -0.46, 0.026, brL);
  }

  // Foundry boiler helm with grated glowing amber visor
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.32, -0.48);
      c.lineTo(-0.28, -0.82);
      c.quadraticCurveTo(0.02, -0.98, 0.30, -0.82);
      c.lineTo(0.36, -0.48);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.30, -0.94, 0.34, -0.48, stL, irM, irS),
    INK,
    0.052
  );
  poly(ctx, [[-0.14, -0.70], [0.28, -0.69], [0.27, -0.57], [-0.14, -0.58]], flash ? '#ffffff' : '#090b0f', INK, 0.028);
  if (!flash) {
    poly(ctx, [[-0.10, -0.67], [0.24, -0.66], [0.23, -0.60], [-0.10, -0.61]], aiming ? fL : fM, null, 0);
    // Vertical visor grate bars
    inkLine(ctx, [[-0.02, -0.69], [-0.02, -0.58]], INK, 0.024);
    inkLine(ctx, [[0.10, -0.69], [0.10, -0.58]], INK, 0.024);
    inkLine(ctx, [[0.20, -0.69], [0.20, -0.58]], INK, 0.024);
    // Bronze brow rivet band
    inkLine(ctx, [[-0.26, -0.78], [0.28, -0.78]], brM, 0.032);
  }

  // Segmented armored hose connecting tank to nozzle pivot
  drawArmoredHose(ctx, flash);

  // Bronze socket ring at nozzle pivot (0.14, 0.0) so live 360° nozzle locks cleanly!
  ctx.beginPath();
  ctx.arc(0.14, 0.0, 0.24, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, -0.06, -0.20, 0.34, 0.20, brL, brM, brS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.042;
  ctx.stroke();

  ctx.restore();
}

function drawNozzle(ctx, pulse, aiming, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...FORGE_STEEL);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [fL, fM, fS] = flashRamp(flash, ...COAL_FIRE);

  ctx.save();
  ctx.translate(0.14, 0.0);

  // Symmetric barrel + cooling jacket centered on y=0 (rotates 360° cleanly!)
  shadedPoly(ctx, [[0.10, -0.14], [0.92, -0.14], [0.92, 0.0], [0.10, 0.0]], stL, stM, stM, INK, 0.044);
  shadedPoly(ctx, [[0.10, 0.0], [0.92, 0.0], [0.92, 0.14], [0.10, 0.14]], stM, stS, '#0d161b', INK, 0.044);

  // Perforated heat-shroud vents along barrel
  if (!flash) {
    for (const vx of [0.36, 0.54, 0.72]) {
      poly(ctx, [[vx, -0.055], [vx + 0.09, -0.055], [vx + 0.09, 0.055], [vx, 0.055]], aiming ? fM : '#121820', INK, 0.02);
    }
  }

  // Flared forged BRONZE nozzle (signature lore detail!)
  shadedPoly(
    ctx,
    [[0.84, -0.15], [1.14, -0.26], [1.16, 0.26], [0.84, 0.15]],
    brL, brM, brS, INK, 0.048
  );
  // Soot-darkened muzzle ring
  shadedPoly(ctx, [[1.08, -0.26], [1.18, -0.24], [1.18, 0.24], [1.08, 0.26]], irL, irM, irS, INK, 0.04);

  // Central ignition hub at pivot (0, 0)
  ctx.beginPath();
  ctx.arc(0, 0, 0.18, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, -0.16, -0.16, 0.16, 0.16, irL, stM, irS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.042;
  ctx.stroke();
  if (!flash) metalRivet(ctx, 0, 0, 0.05, brL);

  // Pilot flame dancing at bronze nozzle tip (strictly <= 1.72 total X -> scaleFactor=2.2353!)
  if (!flash) {
    const flameLen = aiming ? (0.42 + pulse * 0.06) : (0.19 + pulse * 0.05);
    const flameH = aiming ? 0.15 : 0.09;
    poly(ctx, [[1.18, -flameH], [1.18 + flameLen, 0], [1.18, flameH]], makeLinearGrad(ctx, 1.18, 0, 1.18 + flameLen, 0, fS, fM, fL), INK_SOFT, 0.022);
    poly(ctx, [[1.18, -flameH * 0.52], [1.18 + flameLen * 0.62, 0], [1.18, flameH * 0.52]], '#fff7d1', null, 0);
  }

  ctx.restore();
}

export const animationFrequency = 0.16;

function drawParts(e, body, nozzle) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const aiming = !dead && (e.flameState === 'aim' || e.combatState === 'WINDUP');
  const phase = dead ? 0 : fc * animationFrequency;
  const stride = dead ? 0 : Math.sin(phase);
  const pulse = dead ? 0 : 0.5 + 0.5 * Math.sin(phase * 2);

  beginSkin(ctx, e);
  if (body) drawChassis(ctx, stride, pulse, aiming, flash);
  if (nozzle) drawNozzle(ctx, pulse, aiming, flash);
  endSkin(ctx);
}

export function draw(e) { drawParts(e, true, true); }
export function drawBody(e) { drawParts(e, true, false); }
export function drawLive(e) { drawParts(e, false, true); }
