/**
 * love-app/tools/skins/minibosses/chaosHerald.mjs
 * #41 — Ciclope do Caos / Arauto do Caos (CHAOS_HERALD) — Miniboss — Lote 8 (7/7 — FINAL!)
 * Neo-Arcane / Gothic Ink overhaul ("O Flagelo do Apocalipse"):
 * - Titanic armored volcanic cyclops daemon replacing the boxy octagon/bunny-ears legacy sprite:
 *   * Massive sweeping segmented obsidian volcanic horns cracked with glowing magma veins
 *   * Sculpted angular obsidian brow ridge framing one blazing Cyclops Magma Eye
 *     (pupil tracked 360° live in hordeRenderer.lua with hitFlash <= 0 guard!)
 *   * Fanged infernal maw with 4 upper + 3 lower jagged bone tusks & glowing furnace throat
 *   * Heavy obsidian pauldrons trimmed with hell-bronze, magma-fissured crimson carapace,
 *     floating tattered infernal mantle/pelvis plates (no octopus skirt!)
 *   * Thick armored arms ending in huge crushing obsidian-and-lava claws
 * - All 9 atlas poses distinct (CHASE:0..1, WINDUP:0, STRIKE:0, RECOVERY:0, ENRAGED:0,
 *   ENRAGED_STRIKE:0, SPIRAL:0, SPIRAL_ENRAGED:0) + fluid 4-frame Bestiary HD!
 * - SPIRAL:0 & SPIRAL_ENRAGED:0 render the full core + shoulder magma sockets WITHOUT static
 *   arms so hordeRenderer.lua keeps the SpriteBatch (zero skipBatch!) and layers 4/6 spinning
 *   volcanic plasma-claw arms synced to e.spiralAngle with full hitFlash support.
 *
 * Envelope guardrail: baseRadius=30, MB_CELL=256, prefScale=1.9333, maxHalf=116 px (2.000 R).
 * All pixels stay strictly inside X ∈ [-1.66, +1.66], Y ∈ [-1.58, +1.36] on page 2.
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
  flashRamp,
} from '../skinStyle.mjs';

export const animationFrequency = 0.10;

const SKIN_CRIMSON = ['#e3394a', '#a61428', '#420716'];
const SKIN_ENRAGED = ['#ff5947', '#cc1e2d', '#4d0611'];
const OBSIDIAN = ['#565363', '#272530', '#0e0d14'];
const BRONZE_HELL = ['#e8b86b', '#a86f28', '#4d2b0a'];
const MAGMA_CORE = ['#fff2c2', '#ff7b29', '#b81d18'];
const MAGMA_ENRAGED = ['#ffffff', '#ffae42', '#ff2e3d'];
const ASH_DIM = ['#6b6673', '#3b3742', '#1d1b22'];
const FANG_BONE = ['#f2ead8', '#c7bca3', '#6b6252'];

function drawDiamond(ctx, cx, cy, rx, ry, fill, stroke, lw = 0.022) {
  ctx.beginPath();
  ctx.moveTo(cx, cy - ry);
  ctx.lineTo(cx + rx, cy);
  ctx.lineTo(cx, cy + ry);
  ctx.lineTo(cx - rx, cy);
  ctx.closePath();
  if (fill) {
    ctx.fillStyle = fill;
    ctx.fill();
  }
  if (stroke && lw > 0) {
    ctx.strokeStyle = stroke;
    ctx.lineWidth = lw;
    ctx.stroke();
  }
}

function drawVolcanicHorn(ctx, side, colors, rec, enraged, flash) {
  const { obL, obM, obS, mgL, mgM, brM } = colors;
  ctx.save();
  ctx.scale(side, 1);

  // Heavy sweeping volcanic bull/demon horn curving out, up & slightly inward at tip
  const hornTrace = (c) => {
    c.moveTo(0.32, -0.58);
    c.quadraticCurveTo(0.92, -0.78, 1.04, -1.36);
    c.quadraticCurveTo(0.84, -1.16, 0.72, -1.04);
    c.quadraticCurveTo(0.58, -0.82, 0.24, -0.76);
    c.closePath();
  };
  pathFillStroke(
    ctx,
    hornTrace,
    makeLinearGrad(ctx, 0.24, -1.36, 1.04, -0.58, obL, obM, obS),
    INK,
    0.048
  );

  // Clipped horn growth ridges + glowing magma fissure vein
  if (!flash) {
    ctx.save();
    ctx.beginPath();
    hornTrace(ctx);
    ctx.clip();
    inkLine(ctx, [[0.34, -0.68], [0.58, -0.68]], brM, 0.026);
    inkLine(ctx, [[0.46, -0.82], [0.76, -0.80]], INK_SOFT, 0.028);
    inkLine(ctx, [[0.62, -0.96], [0.90, -0.96]], INK_SOFT, 0.026);
    // Glowing lava vein climbing the horn
    if (!rec) {
      inkLine(ctx, [[0.42, -0.72], [0.72, -0.88], [0.90, -1.18]], enraged ? mgL : mgM, 0.032);
    }
    ctx.restore();
    pathFillStroke(ctx, hornTrace, null, INK, 0.046);
  }
  // Horn base collar band
  shadedPoly(ctx, [[0.20, -0.68], [0.46, -0.52], [0.54, -0.64], [0.28, -0.82]], obL, brM, obS, INK, 0.036);
  ctx.restore();
}

function drawClawArm(ctx, side, mode, wave, colors, rec, enraged, flash) {
  const { skL, skM, skS, obL, obM, obS, brL, brM, mgL, mgM, mgD } = colors;
  ctx.save();
  ctx.scale(side, 1);

  let armX = 0.68;
  let armY = -0.10;
  let rot = 0.14 + wave * 0.10;
  if (mode === 'WINDUP') {
    armX = 0.66;
    armY = -0.22;
    rot = -1.14;
  } else if (mode === 'STRIKE') {
    armX = 0.72;
    armY = 0.08;
    rot = 0.72;
  } else if (mode === 'RECOVERY') {
    armX = 0.62;
    armY = 0.14;
    rot = 1.04;
  } else if (enraged) {
    armX = 0.70;
    armY = -0.14;
    rot = -0.16 + wave * 0.12;
  }

  ctx.translate(armX, armY);
  ctx.rotate(rot);

  // Muscular crimson upper arm
  shadedPoly(ctx, [[-0.08, -0.16], [0.34, -0.20], [0.40, 0.14], [-0.08, 0.18]], skL, skM, skS, INK, 0.046);
  if (!flash && !rec) {
    inkLine(ctx, [[0.04, -0.04], [0.28, 0.00]], mgM, 0.024);
  }
  // Obsidian gauntlet forearm with bronze cuff
  shadedPoly(ctx, [[0.24, -0.22], [0.58, -0.18], [0.60, 0.20], [0.26, 0.18]], obL, obM, obS, INK, 0.046);
  inkLine(ctx, [[0.28, -0.18], [0.29, 0.16]], brL, 0.028);
  inkLine(ctx, [[0.52, -0.14], [0.53, 0.16]], brM, 0.022);

  // Three huge crushing volcanic claws
  const clawFill = flash ? '#ffffff' : (rec ? obM : (enraged ? mgL : mgM));
  poly(ctx, [[0.54, -0.20], [0.92, -0.34], [0.76, -0.08], [0.56, -0.08]], clawFill, INK, 0.036);
  poly(ctx, [[0.58, -0.06], [1.00, 0.02], [0.76, 0.12], [0.58, 0.08]], clawFill, INK, 0.036);
  poly(ctx, [[0.54, 0.10], [0.88, 0.30], [0.66, 0.24], [0.50, 0.16]], flash ? '#ffffff' : mgD, INK, 0.034);

  if (!flash && !rec && (mode === 'WINDUP' || mode === 'STRIKE' || enraged)) {
    drawDiamond(ctx, 0.94, 0.00, 0.055, 0.09, mgL, INK, 0.016);
  }
  ctx.restore();
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;

  const wind = e.actionState === 'WINDUP';
  const strike = e.actionState === 'STRIKE';
  const rec = e.actionState === 'RECOVERY';
  const enraged = !!e.enraged;
  const spiral = e.currentSkill === 'CHAOS_SPIRAL' && (wind || strike);

  let mode = 'CHASE';
  if (rec) mode = 'RECOVERY';
  else if (strike) mode = 'STRIKE';
  else if (wind) mode = 'WINDUP';

  const phase = fc * animationFrequency;
  const waveA = dead ? 0 : Math.sin(phase);
  const waveB = dead ? 0 : Math.cos(phase);

  const bodyTy = dead ? 0 : (rec ? 0.15 : (wind ? -0.04 : (strike ? 0.04 : (enraged ? -0.06 + waveA * 0.05 : waveA * 0.065))));
  const bodyTilt = dead ? 0 : (rec ? -0.10 : (strike ? 0.05 : waveB * 0.025));

  const [skL, skM, skS] = flashRamp(flash, ...(enraged ? SKIN_ENRAGED : SKIN_CRIMSON));
  const [obL, obM, obS] = flashRamp(flash, ...OBSIDIAN);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE_HELL);
  const rawMag = rec ? ASH_DIM : (enraged ? MAGMA_ENRAGED : MAGMA_CORE);
  const [mgL, mgM, mgD] = flashRamp(flash, ...rawMag);
  const [fnL, fnM, fnS] = flashRamp(flash, ...FANG_BONE);
  const colors = { skL, skM, skS, obL, obM, obS, brL, brM, brS, mgL, mgM, mgD };

  beginSkin(ctx, e);

  // 1. Broken volcanic ember ring beneath floating tyrant (zero flat grey disc)
  if (!flash && !dead && !rec) {
    ctx.save();
    ctx.strokeStyle = mgD;
    ctx.lineWidth = 0.028;
    ctx.beginPath();
    ctx.ellipse(0, 1.24, enraged ? 0.84 : 0.72, 0.11, 0, -0.4 + waveA * 0.2, 2.3 + waveA * 0.2);
    ctx.stroke();
    ctx.strokeStyle = mgM;
    ctx.lineWidth = 0.022;
    ctx.beginPath();
    ctx.ellipse(0, 1.24, enraged ? 0.84 : 0.72, 0.11, 0, 2.7 + waveA * 0.2, 5.2 + waveA * 0.2);
    ctx.stroke();
    drawDiamond(ctx, -0.76, 1.14 + waveA * 0.06, 0.044, 0.070, mgM, INK, 0.016);
    drawDiamond(ctx, 0.74, 1.12 - waveB * 0.06, 0.042, 0.066, mgL, INK, 0.016);
    ctx.restore();
  }

  ctx.save();
  ctx.translate(0, bodyTy);
  ctx.rotate(bodyTilt);

  // 2. Jagged geometric solar-chaos halo behind horns when ENRAGED
  if (enraged && !flash && !dead) {
    ctx.save();
    const hcx = 0, hcy = -0.34, hr = strike ? 1.06 : 0.96;
    ctx.strokeStyle = mgD;
    ctx.lineWidth = 0.056;
    ctx.beginPath();
    ctx.arc(hcx, hcy, hr, -Math.PI * 0.88, -Math.PI * 0.12);
    ctx.stroke();
    ctx.strokeStyle = mgM;
    ctx.lineWidth = 0.026;
    ctx.beginPath();
    ctx.arc(hcx, hcy, hr, -Math.PI * 0.88, -Math.PI * 0.12);
    ctx.stroke();
    for (const a of [-2.42, -1.96, -1.57, -1.18, -0.72]) {
      const px = hcx + Math.cos(a) * (hr - 0.02);
      const py = hcy + Math.sin(a) * (hr - 0.02);
      const tx = hcx + Math.cos(a) * (hr + (strike ? 0.24 : 0.18));
      const ty = hcy + Math.sin(a) * (hr + (strike ? 0.24 : 0.18));
      const nx = -Math.sin(a) * 0.052;
      const ny = Math.cos(a) * 0.052;
      poly(ctx, [[px - nx, py - ny], [tx, ty], [px + nx, py + ny]], mgL, INK, 0.020);
    }
    ctx.restore();
  }

  // 3. Floating tattered infernal mantle & obsidian skirt-plates (replaces octopus flaps!)
  const mw1 = dead ? 0 : waveA * 0.10;
  const mw2 = dead ? 0 : -waveB * 0.09;
  const mantleTrace = (c) => {
    c.moveTo(-0.62, 0.28);
    c.lineTo(0.62, 0.28);
    c.quadraticCurveTo(0.76, 0.72, 0.62, 1.06 + mw2);
    c.lineTo(0.32, 0.84);
    c.lineTo(0.0, 1.24 + mw1);
    c.lineTo(-0.32, 0.84);
    c.lineTo(-0.62, 1.08 - mw2);
    c.quadraticCurveTo(-0.76, 0.72, -0.62, 0.28);
    c.closePath();
  };
  pathFillStroke(ctx, mantleTrace, makeLinearGrad(ctx, -0.68, 0.28, 0.68, 1.24, skS, obS, '#09030c'), INK, 0.050);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    mantleTrace(ctx);
    ctx.clip();
    // Magma lining rim inside lower mantle tears
    inkLine(ctx, [[-0.56, 0.96 - mw2], [-0.30, 0.78], [0, 1.12 + mw1], [0.30, 0.78], [0.56, 0.94 + mw2]], rec ? ASH_DIM[1] : mgM, 0.028);
    inkLine(ctx, [[0, 0.42], [0, 1.04 + mw1]], brS, 0.024);
    ctx.restore();
    pathFillStroke(ctx, mantleTrace, null, INK, 0.048);
  }

  // Obsidian hip armor tassets with bronze trim
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    shadedPoly(ctx, [[0.14, 0.44], [0.56, 0.42], [0.64, 0.74], [0.22, 0.82]], obL, obM, obS, INK, 0.042);
    if (!flash) {
      inkLine(ctx, [[0.22, 0.48], [0.54, 0.48]], brM, 0.024);
    }
    ctx.restore();
  }

  // 4. Massive sweeping volcanic horns (behind brow!)
  drawVolcanicHorn(ctx, -1, colors, rec, enraged, flash);
  drawVolcanicHorn(ctx, 1, colors, rec, enraged, flash);

  // 4b. Static crushing claw arms drawn BEHIND body/head carapace & pauldrons!
  // (omitted ONLY on SPIRAL / SPIRAL_ENRAGED so Lua spins 4/6 claws!)
  if (!spiral) {
    drawClawArm(ctx, -1, mode, waveB, colors, rec, enraged, flash);
    drawClawArm(ctx, 1, mode, -waveB, colors, rec, enraged, flash);
  }

  // 5. Titanic armored cyclops body/head carapace
  const bodyTrace = (c) => {
    c.moveTo(-0.56, -0.60);
    c.quadraticCurveTo(0, -0.92, 0.56, -0.60);
    c.lineTo(0.76, -0.14);
    c.lineTo(0.56, 0.48);
    c.quadraticCurveTo(0, 0.72, -0.56, 0.48);
    c.lineTo(-0.76, -0.14);
    c.closePath();
  };
  pathFillStroke(ctx, bodyTrace, makeLinearGrad(ctx, -0.68, -0.88, 0.68, 0.68, skL, skM, skS), INK, 0.056);

  // Clipped volcanic carapace shadows & glowing magma fissures
  ctx.save();
  ctx.beginPath();
  bodyTrace(ctx);
  ctx.clip();
  // Cast deep right-side core shadow plane
  poly(ctx, [[-0.80, -0.90], [-0.14, -0.90], [-0.20, 0.74], [-0.80, 0.74]], skS, null, 0);
  if (!flash) {
    // Cracked magma veins radiating from eye socket
    const crackCol = rec ? ASH_DIM[1] : (enraged ? mgL : mgM);
    inkLine(ctx, [[-0.42, -0.34], [-0.62, -0.16], [-0.52, 0.14]], crackCol, 0.026);
    inkLine(ctx, [[0.42, -0.34], [0.64, -0.14], [0.54, 0.16]], crackCol, 0.026);
    inkLine(ctx, [[-0.28, -0.62], [-0.16, -0.78]], crackCol, 0.022);
    inkLine(ctx, [[0.28, -0.62], [0.18, -0.78]], crackCol, 0.022);
  }
  ctx.restore();
  pathFillStroke(ctx, bodyTrace, null, INK, 0.054);

  // Heavy obsidian shoulder pauldrons with hell-bronze edges
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    const pTrace = (c) => {
      c.moveTo(0.42, -0.52);
      c.lineTo(0.78, -0.58);
      c.lineTo(0.92, -0.24);
      c.lineTo(0.68, -0.02);
      c.lineTo(0.48, -0.16);
      c.closePath();
    };
    pathFillStroke(ctx, pTrace, makeLinearGrad(ctx, 0.42, -0.58, 0.92, -0.02, side < 0 ? obM : obL, obM, obS), INK, 0.044);
    if (!flash) {
      inkLine(ctx, [[0.48, -0.46], [0.78, -0.48]], brL, 0.026);
      // Glowing spiral-arm socket gem on shoulders when in SPIRAL mode
      if (spiral) {
        drawDiamond(ctx, 0.72, -0.26, 0.09, 0.11, mgL, INK, 0.020);
      }
    }
    ctx.restore();
  }

  // Obsidian central crown-plate between horns
  shadedPoly(ctx, [[-0.26, -0.82], [0, -0.94], [0.26, -0.82], [0.18, -0.56], [0, -0.46], [-0.18, -0.56]], obL, obM, obS, INK, 0.042);
  drawDiamond(ctx, 0, -0.68, 0.075, 0.115, brM, INK, 0.022);
  drawDiamond(ctx, 0, -0.68, 0.036, 0.064, rec ? mgD : mgL, null, 0);

  // 6. Blazing Cyclops Eye (center Y = -0.18, matches live pupil tracker in hordeRenderer.lua!)
  const eyeY = wind ? -0.22 : (strike ? -0.14 : -0.18);
  const eyeRx = 0.39;
  const eyeRy = rec ? 0.11 : (enraged ? 0.25 : 0.22);

  // Deep obsidian recessed eye socket
  const socketTrace = (c) => {
    c.moveTo(-eyeRx - 0.08, eyeY);
    c.lineTo(-0.14, eyeY - eyeRy - 0.08);
    c.lineTo(0.14, eyeY - eyeRy - 0.08);
    c.lineTo(eyeRx + 0.08, eyeY);
    c.lineTo(0.14, eyeY + eyeRy + 0.08);
    c.lineTo(-0.14, eyeY + eyeRy + 0.08);
    c.closePath();
  };
  pathFillStroke(ctx, socketTrace, flash ? '#c8e5ff' : '#0b040c', INK, 0.044);

  // Blazing sclera
  const eyeTrace = (c) => {
    c.moveTo(-eyeRx, eyeY);
    c.quadraticCurveTo(0, eyeY - eyeRy * 1.45, eyeRx, eyeY);
    c.quadraticCurveTo(0, eyeY + eyeRy * 1.45, -eyeRx, eyeY);
    c.closePath();
  };
  if (flash) {
    pathFillStroke(ctx, eyeTrace, '#ffffff', INK, 0.036);
  } else {
    pathFillStroke(ctx, eyeTrace, makeLinearGrad(ctx, 0, eyeY - eyeRy, 0, eyeY + eyeRy, mgL, mgM, mgD), INK, 0.036);
    if (rec) {
      // Half-shut drooping eyelid shadow
      poly(ctx, [[-eyeRx, eyeY], [eyeRx, eyeY], [0.16, eyeY - eyeRy * 1.2], [-0.16, eyeY - eyeRy * 1.2]], obS, INK, 0.022);
    } else {
      // Baked subtle pupil for Bestiary HD / fallback (covered accurately by live tracking pupil in combat!)
      drawDiamond(ctx, 0, eyeY, 0.068, eyeRy * 0.86, INK, null, 0);
      drawDiamond(ctx, -0.09, eyeY - eyeRy * 0.34, 0.042, 0.042, '#ffffff', null, 0);
    }
  }

  // Fierce sculpted armored obsidian brow ridge (angry downward V toward center!)
  const browTrace = (c) => {
    c.moveTo(-0.56, eyeY - 0.16);
    c.lineTo(0, eyeY - (rec ? 0.06 : 0.14));
    c.lineTo(0.56, eyeY - 0.16);
    c.lineTo(0.46, eyeY - 0.34);
    c.lineTo(0, eyeY - 0.28);
    c.lineTo(-0.46, eyeY - 0.34);
    c.closePath();
  };
  pathFillStroke(ctx, browTrace, makeLinearGrad(ctx, -0.52, eyeY - 0.34, 0.52, eyeY - 0.06, obL, obM, obS), INK, 0.044);
  if (!flash) {
    inkLine(ctx, [[-0.44, eyeY - 0.22], [0, eyeY - (rec ? 0.12 : 0.20)], [0.44, eyeY - 0.22]], brM, 0.022);
  }

  // 7. Fanged infernal maw with furnace glow (replaces legacy goofy smile!)
  const mawY = rec ? 0.30 : (strike ? 0.32 : 0.29);
  const mawH = strike ? 0.22 : (wind ? 0.19 : 0.16);
  const mawTrace = (c) => {
    c.moveTo(-0.36, mawY - 0.02);
    c.lineTo(0.36, mawY - 0.02);
    c.lineTo(0.26, mawY + mawH);
    c.lineTo(0, mawY + mawH + 0.06);
    c.lineTo(-0.26, mawY + mawH);
    c.closePath();
  };
  pathFillStroke(ctx, mawTrace, flash ? '#c8e5ff' : (rec ? '#140b12' : '#26040b'), INK, 0.040);

  if (!flash) {
    // Inner throat ember glow
    if (!rec) {
      poly(ctx, [[-0.22, mawY + 0.04], [0.22, mawY + 0.04], [0.14, mawY + mawH - 0.02], [-0.14, mawY + mawH - 0.02]], mgD, null, 0);
      inkLine(ctx, [[-0.14, mawY + mawH * 0.56], [0, mawY + mawH * 0.68], [0.14, mawY + mawH * 0.56]], mgM, 0.024);
    }
    // 4 upper + 3 lower jagged bone fangs
    for (const fx of [-0.26, -0.10, 0.10, 0.26]) {
      const len = Math.abs(fx) > 0.2 ? 0.11 : 0.085;
      poly(ctx, [[fx - 0.045, mawY - 0.01], [fx, mawY + len], [fx + 0.045, mawY - 0.01]], fnL, INK, 0.018);
    }
    for (const fx of [-0.18, 0.0, 0.18]) {
      poly(ctx, [[fx - 0.04, mawY + mawH + 0.01], [fx, mawY + mawH - 0.08], [fx + 0.04, mawY + mawH + 0.01]], fnM, INK, 0.018);
    }
  }

  // 8. Contained magma arc connecting raised fists on WINDUP (non-spiral)
  if (!spiral && wind && !flash && !dead) {
    ctx.save();
    ctx.strokeStyle = mgL;
    ctx.lineWidth = 0.048;
    ctx.beginPath();
    ctx.moveTo(-0.88, -0.96);
    ctx.quadraticCurveTo(0, -1.32, 0.88, -0.96);
    ctx.stroke();
    drawDiamond(ctx, 0, -1.14, 0.09, 0.14, '#ffffff', INK, 0.020);
    ctx.restore();
  }

  // 10. Magma cleave wake during STRIKE / ENRAGED_STRIKE (non-spiral)
  if (!spiral && strike && !flash && !dead) {
    ctx.save();
    ctx.strokeStyle = mgM;
    ctx.lineWidth = enraged ? 0.056 : 0.044;
    ctx.beginPath();
    ctx.arc(0, 0.30, 1.18, 0.24, Math.PI - 0.24);
    ctx.stroke();
    ctx.strokeStyle = mgL;
    ctx.lineWidth = 0.024;
    ctx.beginPath();
    ctx.arc(0, 0.30, 1.22, 0.42, Math.PI - 0.42);
    ctx.stroke();
    ctx.restore();
  }

  // 11. Ash dissipation shards on RECOVERY
  if (rec && !flash && !dead) {
    drawDiamond(ctx, 0.32, -0.96, 0.044, 0.068, ASH_DIM[1], INK, 0.016);
    drawDiamond(ctx, -0.36, -0.88, 0.038, 0.058, ASH_DIM[1], INK, 0.016);
  }

  ctx.restore();
  endSkin(ctx);
}

export function drawDying(e, t) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha *= Math.max(0, 1 - t);
  draw(e);
  ctx.restore();
}
