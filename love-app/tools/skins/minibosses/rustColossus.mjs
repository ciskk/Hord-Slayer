/**
 * love-app/tools/skins/minibosses/rustColossus.mjs
 * #28 — Colosso Ferruginoso (RUST_COLOSSUS) — MINIBOSS (Lote 6 Finale: Colossos de Pedra, Basalto & Ferro Oxidado, 4/4)
 * Neo-Arcane / Gothic Ink overhaul ("Titã da Forja Arruinada"):
 * - Largest miniboss construct in the game (radius=32): riveted oxidized-iron slabs, dark forged-steel
 *   I-beams, subtle dried-blood streaks & dangling snapped iron chains
 * - Broad locomotive chest firebox grate exposing live pulsing ember fire (amber -> ruby ENRAGED -> dark RECOVERY)
 * - Twin riveted shoulder exhaust flues venting ember sparks (WINDUP/BOULDER/ENRAGED) or cooling steam (RECOVERY)
 * - Sunken cast-iron bunker head with central cage bar splitting the glowing visor
 * - Colossal crane-loader arms hoisting a dark-basalt magma-veined boulder matched 1:1 with
 *   hazardsRenderer.lua:1618 (#2d3436 basalt + #d35400 / #f1c40f / #f39c12 magma fissures!)
 * - Fixes legacy 6/8 cloned frames & activates BOULDER:0 in real combat via hordeRenderer.lua:322:
 *   - CHASE:0..1: heavy alternating stride, swinging loader arms & swaying broken chains
 *   - WINDUP:0: raising the magma-veined basalt boulder mid-high
 *   - BOULDER:0: boulder hoisted high overhead before hurling
 *   - STRIKE:0 / ENRAGED_STRIKE:0: forward-down heave thrust + magma basalt shards & shock arc
 *   - RECOVERY:0: hunched forward, dimmed firebox/visor & inked cooling steam clouds
 *   - ENRAGED:0: vivid crimson overpressure cracks across oxidized plates
 * - Upgrades Bestiary HD from static 1 frame (512px) -> animated 4 frames (1024px) (39/41 animated!)
 *
 * Envelope guardrail: baseRadius=32, MB_CELL=256, prefScale=1.8125, maxHalf=120 px (2.06896 R).
 * All pixels across all 8 frames stay strictly inside X ∈ [-1.62, +1.68], Y ∈ [-1.74, +1.28]
 * so scaleFactor=1.8125 locks uniformly.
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

const RUST_PLATE = ['#b85828', '#753116', '#2e120a'];
const RUST_DARK = ['#7a391c', '#471e10', '#1c0b07'];
const STEEL_GIRDER = ['#545c68', '#2a303a', '#10141b'];
const BLOOD_STAIN = 'rgba(92, 18, 22, 0.55)';
const FIREBOX = ['#fff3b8', '#ff9824', '#bd320c'];
const ENRAGED_CORE = ['#ffd8e0', '#ff3b52', '#8f0a20'];
const BOULDER_ROCK = ['#4a5259', '#2d3436', '#151a1e'];
const STEAM = ['#7a808a', '#494e59', '#22262e'];

function traceHull(c) {
  c.moveTo(-0.92, -0.50);
  c.lineTo(-0.68, -0.82);
  c.lineTo(-0.30, -0.64);
  c.lineTo(0.30, -0.64);
  c.lineTo(0.68, -0.82);
  c.lineTo(0.92, -0.50);
  c.lineTo(0.84, 0.44);
  c.lineTo(0.50, 0.62);
  c.lineTo(-0.56, 0.60);
  c.lineTo(-0.86, 0.42);
  c.closePath();
}

function drawSteamPuff(ctx, x, y, r, flash) {
  const [smL, smM, smS] = flashRamp(flash, ...STEAM);
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, x - r, y - r, x + r, y + r, smL, smM, smS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.036;
  ctx.stroke();
}

function drawLegs(ctx, walk, braced, flash) {
  const [rpL, rpM, rpS] = flashRamp(flash, ...RUST_PLATE);
  const [rdL, rdM, rdS] = flashRamp(flash, ...RUST_DARK);
  const [sgL, sgM, sgS] = flashRamp(flash, ...STEEL_GIRDER);

  const rx = braced ? -0.48 : (-0.42 - walk * 0.14);
  const fx = braced ? 0.48 : (0.42 + walk * 0.14);
  const rLift = braced ? 0 : Math.max(0, -walk) * 0.08;
  const fLift = braced ? 0 : Math.max(0, walk) * 0.08;

  // Left pillar leg
  shadedPoly(ctx, [[rx - 0.25, 0.30 - rLift * 0.5], [rx + 0.22, 0.30 - rLift * 0.5], [rx + 0.20, 0.78 - rLift], [rx - 0.28, 0.80 - rLift]], rdL, rdM, rdS, INK, 0.056);
  shadedPoly(ctx, [[rx - 0.32, 0.76 - rLift], [rx + 0.22, 0.76 - rLift], [rx + 0.26, 0.96 - rLift], [rx - 0.34, 0.96 - rLift]], sgM, sgS, '#080b10', INK, 0.056);
  shadedPoly(ctx, [[rx - 0.26, 0.48 - rLift * 0.7], [rx + 0.20, 0.48 - rLift * 0.7], [rx + 0.20, 0.60 - rLift * 0.7], [rx - 0.26, 0.60 - rLift * 0.7]], sgL, sgM, sgS, INK, 0.036);

  // Right pillar leg
  shadedPoly(ctx, [[fx - 0.22, 0.30 - fLift * 0.5], [fx + 0.26, 0.30 - fLift * 0.5], [fx + 0.28, 0.78 - fLift], [fx - 0.20, 0.80 - fLift]], rpL, rpM, rpS, INK, 0.056);
  shadedPoly(ctx, [[fx - 0.22, 0.76 - fLift], [fx + 0.32, 0.76 - fLift], [fx + 0.36, 0.96 - fLift], [fx - 0.26, 0.96 - fLift]], sgL, sgM, sgS, INK, 0.056);
  shadedPoly(ctx, [[fx - 0.20, 0.48 - fLift * 0.7], [fx + 0.26, 0.48 - fLift * 0.7], [fx + 0.26, 0.60 - fLift * 0.7], [fx - 0.20, 0.60 - fLift * 0.7]], sgL, sgM, sgS, INK, 0.036);
  if (!flash) {
    metalRivet(ctx, fx + 0.08, 0.54 - fLift * 0.7, 0.026, '#d6dee6');
  }
}

function drawShoulderFlues(ctx, wind, boulder, recovery, enraged, pulse, flash) {
  const [sgL, sgM, sgS] = flashRamp(flash, ...STEEL_GIRDER);
  const [fL, fM, fS] = flashRamp(flash, ...(enraged ? ENRAGED_CORE : FIREBOX));

  for (const side of [-1, 1]) {
    const fx = side * 0.64;
    shadedPoly(ctx, [[fx - 0.11, -0.96], [fx + 0.11, -0.96], [fx + 0.13, -0.66], [fx - 0.13, -0.66]], sgL, sgM, sgS, INK, 0.044);
    shadedPoly(ctx, [[fx - 0.14, -1.02], [fx + 0.14, -1.02], [fx + 0.13, -0.93], [fx - 0.13, -0.93]], sgM, sgS, '#0a0d12', INK, 0.036);
    if (!flash) {
      if (recovery) {
        drawSteamPuff(ctx, fx + side * 0.10, -1.16, 0.12, flash);
        drawSteamPuff(ctx, fx + side * 0.24, -1.32, 0.14, flash);
      } else if (enraged || wind || boulder) {
        const h = (enraged ? 0.28 : 0.20) + pulse * 0.07;
        poly(ctx, [[fx - 0.08, -1.02], [fx, -1.02 - h], [fx + 0.08, -1.02]], fS, null, 0);
        poly(ctx, [[fx - 0.05, -1.02], [fx, -1.02 - h * 0.7], [fx + 0.05, -1.02]], fM, null, 0);
        poly(ctx, [[fx - 0.025, -1.02], [fx, -1.02 - h * 0.4], [fx + 0.025, -1.02]], fL, null, 0);
      }
    }
  }
}

function drawBoulderSlab(ctx, cx, cy, scale, flash, enraged) {
  const [brL, brM, brS] = flashRamp(flash, ...BOULDER_ROCK);
  const magmaOuter = flash ? '#ffffff' : (enraged ? '#ff3b52' : '#d35400');
  const magmaCore = flash ? '#ffffff' : (enraged ? '#ffd8e0' : '#f1c40f');
  const coreDot = flash ? '#ffffff' : (enraged ? '#ff4757' : '#f39c12');

  ctx.save();
  ctx.translate(cx, cy);
  ctx.scale(scale, scale);

  // Faceted volcanic basalt boulder matched 1:1 with hazardsRenderer.lua:1618
  const pts = [
    [-0.90, -0.10],
    [-0.64, -0.60],
    [-0.08, -0.78],
    [0.58, -0.62],
    [0.92, -0.16],
    [0.74, 0.24],
    [0.14, 0.34],
    [-0.56, 0.24],
  ];
  shadedPoly(ctx, pts, brL, brM, brS, '#1e272e', 0.056);

  if (!flash) {
    // Cool lower bevel
    poly(ctx, [[-0.86, 0.02], [0.88, -0.02], [0.72, 0.22], [0.14, 0.32], [-0.54, 0.22]], 'rgba(10, 14, 18, 0.44)', null, 0);
    // Magma cracks (exact match to BOULDER projectile palette!)
    inkLine(ctx, [[-0.56, -0.22], [-0.04, -0.12], [0.46, 0.08]], magmaOuter, 0.072);
    inkLine(ctx, [[-0.04, -0.12], [0.18, -0.54]], magmaOuter, 0.062);
    inkLine(ctx, [[-0.32, -0.18], [-0.04, -0.12], [0.28, 0.01]], magmaCore, 0.032);
    inkLine(ctx, [[-0.04, -0.12], [0.12, -0.44]], magmaCore, 0.028);
    // Glowing hot center
    ctx.beginPath();
    ctx.arc(-0.04, -0.12, 0.14, 0, Math.PI * 2);
    ctx.fillStyle = coreDot;
    ctx.fill();
    ctx.beginPath();
    ctx.arc(-0.04, -0.12, 0.06, 0, Math.PI * 2);
    ctx.fillStyle = magmaCore;
    ctx.fill();
  }

  ctx.restore();
}

function drawCraneArm(ctx, side, shoulderX, shoulderY, handX, handY, flash) {
  const [rpL, rpM, rpS] = flashRamp(flash, ...RUST_PLATE);
  const [rdL, rdM, rdS] = flashRamp(flash, ...RUST_DARK);
  const [sgL, sgM, sgS] = flashRamp(flash, ...STEEL_GIRDER);

  const cL = side < 0 ? rdL : rpL;
  const cM = side < 0 ? rdM : rpM;
  const cS = side < 0 ? rdS : rpS;

  const dx = handX - shoulderX;
  const dy = handY - shoulderY;
  const len = Math.hypot(dx, dy) || 1;
  const nx = (-dy / len) * 0.175;
  const ny = (dx / len) * 0.175;

  // Heavy girder forearm
  shadedPoly(
    ctx,
    [[shoulderX + nx, shoulderY + ny], [handX + nx * 0.85, handY + ny * 0.85], [handX - nx * 0.85, handY - ny * 0.85], [shoulderX - nx, shoulderY - ny]],
    sgL, sgM, sgS, INK, 0.056
  );
  if (!flash) {
    // Bright hydraulic steel strut parallel to girder
    inkLine(ctx, [[shoulderX - nx * 0.5, shoulderY - ny * 0.5], [handX - nx * 0.45, handY - ny * 0.45]], '#9aa8b8', 0.036);
  }

  // Giant faceted oxidized-iron loader gauntlet
  const gPts = [
    [handX - side * 0.24, handY - 0.22],
    [handX + side * 0.14, handY - 0.30],
    [handX + side * 0.32, handY - 0.04],
    [handX + side * 0.24, handY + 0.28],
    [handX - side * 0.04, handY + 0.32],
    [handX - side * 0.24, handY + 0.14],
  ];
  shadedPoly(ctx, gPts, cL, cM, cS, INK, 0.06);
  if (!flash) {
    // Steel reinforcement rib + rivets
    inkLine(ctx, [[handX - side * 0.12, handY - 0.06], [handX + side * 0.22, handY + 0.02]], sgL, 0.072);
    metalRivet(ctx, handX - side * 0.12, handY - 0.12, 0.026, '#e2e9f0');
    metalRivet(ctx, handX + side * 0.10, handY + 0.18, 0.026, '#e2e9f0');
  }
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const state = e.actionState || 'CHASE';
  const wind = !dead && state === 'WINDUP';
  const boulder = wind && e.currentSkill === 'BOULDER_TOSS';
  const strike = !dead && state === 'STRIKE';
  const recovery = !dead && state === 'RECOVERY';
  const enraged = !!e.enraged;
  const braced = wind || strike || recovery;

  const phase = fc * animationFrequency;
  const walk = dead ? 0 : Math.cos(phase);
  const pulse = 0.5 + 0.5 * Math.sin(phase);

  const dropY = recovery ? 0.12 : (strike ? 0.06 : (wind ? -0.04 : -Math.abs(walk) * 0.035));
  const leanX = strike ? 0.10 : (recovery ? 0.04 : walk * 0.035);

  const [rpL, rpM, rpS] = flashRamp(flash, ...RUST_PLATE);
  const [sgL, sgM, sgS] = flashRamp(flash, ...STEEL_GIRDER);
  const [fL, fM, fS] = flashRamp(flash, ...(enraged ? ENRAGED_CORE : FIREBOX));

  beginSkin(ctx, e);

  // 1. Colossal girder-braced pillar legs
  drawLegs(ctx, walk, braced, flash);

  // 2. Torso assembly
  ctx.save();
  ctx.translate(leanX, dropY);

  // Twin riveted shoulder exhaust flues
  drawShoulderFlues(ctx, wind, boulder, recovery, enraged, pulse, flash);

  // Broad riveted oxidized-iron colossus hull (100% clipped!)
  pathFillStroke(ctx, traceHull, makeLinearGrad(ctx, -0.92, -0.82, 0.92, 0.62, rpL, rpM, rpS), null, 0);

  ctx.save();
  ctx.beginPath();
  traceHull(ctx);
  ctx.clip();

  if (!flash) {
    // Deep cool-shadow lower-right & rear plane
    poly(ctx, [[-0.96, -0.86], [-0.36, -0.86], [-0.28, 0.66], [-0.96, 0.66]], 'rgba(20, 12, 12, 0.44)', null, 0);
    poly(ctx, [[-0.96, 0.28], [0.96, 0.28], [0.96, 0.66], [-0.96, 0.66]], 'rgba(14, 10, 12, 0.40)', null, 0);
    // Sunlit top-left oxidized iron bevel
    poly(ctx, [[-0.92, -0.50], [-0.68, -0.82], [-0.30, -0.64], [-0.38, -0.46], [-0.64, -0.60], [-0.78, -0.36]], 'rgba(242, 178, 128, 0.28)', null, 0);
    poly(ctx, [[0.30, -0.64], [0.68, -0.82], [0.92, -0.50], [0.76, -0.36], [0.60, -0.60], [0.36, -0.46]], 'rgba(235, 165, 118, 0.22)', null, 0);

    // Subtle dried-blood streaks over oxidized armor (per lore)
    inkLine(ctx, [[-0.64, -0.46], [-0.58, -0.02]], BLOOD_STAIN, 0.085);
    inkLine(ctx, [[0.56, -0.42], [0.64, 0.14]], BLOOD_STAIN, 0.095);
    inkLine(ctx, [[0.42, -0.50], [0.46, -0.18]], BLOOD_STAIN, 0.055);

    // Structural steel I-beam cross-straps
    shadedPoly(ctx, [[-0.96, -0.32], [0.96, -0.32], [0.96, -0.20], [-0.96, -0.20]], sgL, sgM, sgS, INK, 0.032);
    shadedPoly(ctx, [[-0.96, 0.36], [0.96, 0.36], [0.96, 0.48], [-0.96, 0.48]], sgL, sgM, sgS, INK, 0.032);

    // Bolted corner rivets
    for (const [rx, ry] of [[-0.62, -0.26], [-0.26, -0.26], [0.26, -0.26], [0.62, -0.26], [-0.52, 0.42], [0.52, 0.42]]) {
      metalRivet(ctx, rx, ry, 0.028, '#e8eef5');
    }

    // Blazing crimson overpressure cracks on ENRAGED
    if (enraged && !recovery) {
      inkLine(ctx, [[-0.78, -0.44], [-0.54, -0.18], [-0.40, -0.02]], fM, 0.052);
      inkLine(ctx, [[0.46, -0.38], [0.66, -0.12], [0.58, 0.16]], fM, 0.052);
      inkLine(ctx, [[-0.78, -0.44], [-0.54, -0.18], [-0.40, -0.02]], fL, 0.022);
      inkLine(ctx, [[0.46, -0.38], [0.66, -0.12], [0.58, 0.16]], fL, 0.022);
    }
  }

  ctx.restore();
  pathFillStroke(ctx, traceHull, null, INK, 0.062);

  // Dangling snapped iron chains hanging from lower hull rings
  if (!flash) {
    const chainSway = dead ? 0 : walk * 0.08;
    for (const side of [-1, 1]) {
      const cx = side * 0.66;
      const cy = 0.50;
      inkLine(ctx, [[cx, cy], [cx + chainSway, cy + 0.18], [cx + chainSway * 1.4, cy + 0.34]], INK, 0.075);
      inkLine(ctx, [[cx, cy], [cx + chainSway, cy + 0.18], [cx + chainSway * 1.4, cy + 0.34]], sgL, 0.032);
    }
  }

  // Recessed locomotive chest firebox grate
  const traceBox = (c) => {
    c.moveTo(-0.38, -0.20);
    c.lineTo(0.38, -0.20);
    c.lineTo(0.46, 0.28);
    c.lineTo(0.18, 0.36);
    c.lineTo(-0.18, 0.36);
    c.lineTo(-0.46, 0.28);
    c.closePath();
  };
  pathFillStroke(ctx, traceBox, flash ? '#e6f0fb' : '#130e10', sgL, 0.06);
  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceBox(ctx);
    ctx.clip();
    if (recovery) {
      poly(ctx, [[-0.46, 0.14], [0.46, 0.14], [0.46, 0.38], [-0.46, 0.38]], '#3b1c17', null, 0);
    } else {
      const boost = (wind || boulder || strike || enraged) ? 0.08 : 0;
      poly(ctx, [[-0.44, 0.36], [-0.28, -0.10 - boost], [0, -0.22 - boost], [0.28, -0.06], [0.44, 0.36]], fS, null, 0);
      poly(ctx, [[-0.30, 0.36], [-0.12, -0.06 - boost * 0.5], [0.06, -0.18 - boost * 0.5], [0.28, 0.36]], fM, null, 0);
      poly(ctx, [[-0.14, 0.36], [0, 0.02 - pulse * 0.05], [0.14, 0.36]], fL, null, 0);
    }
    // 4 heavy vertical iron grate bars
    for (const gx of [-0.24, -0.08, 0.08, 0.24]) {
      inkLine(ctx, [[gx, -0.22], [gx, 0.38]], INK, 0.048);
      inkLine(ctx, [[gx, -0.22], [gx, 0.38]], sgM, 0.02);
    }
    ctx.restore();
    pathFillStroke(ctx, traceBox, null, INK, 0.048);
  }

  // Sunken cast-iron bunker head
  const headPts = [[-0.32, -0.58], [-0.28, -0.98], [-0.12, -1.04], [0.14, -1.04], [0.30, -0.96], [0.34, -0.58]];
  shadedPoly(ctx, headPts, sgL, sgM, sgS, INK, 0.056);
  if (!flash) {
    poly(ctx, [[-0.22, -0.84], [0.24, -0.84], [0.22, -0.68], [-0.20, -0.68]], '#0f1218', INK, 0.032);
    if (!recovery) {
      inkLine(ctx, [[-0.17, -0.76], [0.19, -0.76]], (wind || boulder || strike || enraged) ? fM : fS, 0.068);
      inkLine(ctx, [[-0.15, -0.76], [0.17, -0.76]], fL, 0.03);
    }
    // Central vertical cage bar splitting the visor
    inkLine(ctx, [[0.01, -0.87], [0.01, -0.65]], INK, 0.048);
    inkLine(ctx, [[0.01, -0.87], [0.01, -0.65]], sgM, 0.018);
  }

  ctx.restore();

  // 3. Colossal crane-loader arms & riveted gauntlets + hoisted basalt boulder (1:1 w/ hazardsRenderer!)
  if (boulder) {
    drawCraneArm(ctx, -1, -0.78 + leanX, -0.34 + dropY, -0.92, -0.82, flash);
    drawCraneArm(ctx, 1, 0.78 + leanX, -0.34 + dropY, 0.92, -0.82, flash);
    drawBoulderSlab(ctx, 0, -1.02, 0.88, flash, enraged);
  } else if (wind) {
    drawCraneArm(ctx, -1, -0.78 + leanX, -0.34 + dropY, -0.98, -0.58, flash);
    drawCraneArm(ctx, 1, 0.78 + leanX, -0.34 + dropY, 0.98, -0.58, flash);
    drawBoulderSlab(ctx, 0, -0.78, 0.80, flash, enraged);
  } else if (strike) {
    drawCraneArm(ctx, -1, -0.74 + leanX, -0.34 + dropY, -0.60, 0.34, flash);
    drawCraneArm(ctx, 1, 0.78 + leanX, -0.34 + dropY, 1.12, 0.34, flash);
    if (!flash) {
      // Crisp magma shock arc & tossed dark-basalt rubble shards (X <= 1.66)
      inkLine(ctx, [[0.66, 0.88], [1.14, 0.76], [1.62, 0.92]], fM, 0.068);
      inkLine(ctx, [[0.72, 0.88], [1.14, 0.78], [1.56, 0.92]], fL, 0.028);
      shadedPoly(ctx, [[0.92, 0.86], [1.12, 0.68], [1.26, 0.88]], BOULDER_ROCK[0], BOULDER_ROCK[1], BOULDER_ROCK[2], INK, 0.036);
      shadedPoly(ctx, [[1.32, 0.94], [1.48, 0.78], [1.58, 0.96]], BOULDER_ROCK[0], BOULDER_ROCK[1], BOULDER_ROCK[2], INK, 0.034);
    }
  } else if (recovery) {
    drawCraneArm(ctx, -1, -0.78 + leanX, -0.32 + dropY, -1.04, 0.44, flash);
    drawCraneArm(ctx, 1, 0.78 + leanX, -0.32 + dropY, 1.04, 0.44, flash);
  } else {
    drawCraneArm(ctx, -1, -0.78 + leanX, -0.34 + dropY, -1.06, 0.24 - walk * 0.14 + dropY, flash);
    drawCraneArm(ctx, 1, 0.78 + leanX, -0.34 + dropY, 1.06, 0.24 + walk * 0.14 + dropY, flash);
  }

  endSkin(ctx);
}

export function drawDying(e, t) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, t * 6);
  ctx.scale(1 + t * 0.04, Math.max(0.25, 1 - t * 0.45));
  draw(e);
  ctx.restore();
}
