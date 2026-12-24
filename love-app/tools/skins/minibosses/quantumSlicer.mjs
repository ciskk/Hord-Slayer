/**
 * love-app/tools/skins/minibosses/quantumSlicer.mjs
 * #39 — Fatiador Quântico (QUANTUM_SLICER) — Miniboss — Lote 8 (5/7)
 * Neo-Arcane / Gothic Ink overhaul ("Lâmina do Espaço-Tempo"):
 * - Armored dimensional duelist replacing the boxy legacy robot: split-crest gothic helm
 *   with beveled visor & bright V-slit eye, tapered indigo-obsidian cuirass (clipped facets
 *   + INK re-stroke), pointed silver-trimmed pauldrons, runic belt, articulated swordsman
 *   greaves/tassets, and two undulating torn astral scarf ribbons trailing behind (-X)
 * - Twin curved space-time blades held in iron gauntlets: obsidian spine with fuller groove
 *   + prismatic magenta (#ed65ff) & electric cyan (#81ecec) cutting edge matching the 4
 *   teleport X-slash projectiles (shifts to crimson #ff3b5c when ENRAGED, dim slate in RECOVERY)
 * - 7 distinct combat states (CHASE:0..1, WINDUP:0, STRIKE:0, RECOVERY:0, ENRAGED:0,
 *   ENRAGED_STRIKE:0) + upgrades the LAST static Bestiary HD sprite (1 -> 4 frames -> 41/41!)
 *
 * Envelope guardrail: baseRadius=23, MB_CELL=256, prefScale=2.5217, maxHalf=116 px (2.000 R).
 * All pixels stay strictly inside X ∈ [-1.72, +1.72], Y ∈ [-1.62, +1.28] across all 7 frames.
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

export const animationFrequency = 0.12;

const ARMOR_INDIGO = ['#7e6be6', '#44309c', '#1c1147'];
const ARMOR_OBSIDIAN = ['#565c78', '#272a3d', '#0f101a'];
const SILVER_RIM = ['#dce4f2', '#8f9bb5', '#42495e'];
const SCARF_VOID = ['#6834b8', '#2c1159', '#120529'];
const RIFT_MAG = ['#ffd6ff', '#ed65ff', '#8719a6'];
const RIFT_CYAN = ['#d6ffff', '#81ecec', '#188894'];
const RIFT_CRIM = ['#ffd8de', '#ff3b5c', '#940d26'];
const RIFT_DIM = ['#687182', '#3d4352', '#202430'];

function drawDiamond(ctx, cx, cy, rx, ry, fill, stroke, lw = 0.024) {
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

function drawQuantumBlade(ctx, side, colors, wind, rec, enraged, flash) {
  //side: -1 (rear/left arm) or +1 (front/right arm)
  const { irL, irM, irS, agL, agM, agS, acL, acM, acD, cyL, cyM, cyD } = colors;
  ctx.save();
  ctx.scale(side, 1);

  // Armored forearm & gauntlet cuff
  shadedPoly(ctx, [[-0.08, -0.09], [0.22, -0.08], [0.25, 0.11], [-0.08, 0.11]], irL, irM, irS, INK, 0.040);
  inkLine(ctx, [[0.10, -0.07], [0.11, 0.09]], agL, 0.020);
  // Gauntlet fist & pommel crystal
  poly(ctx, [[0.18, -0.09], [0.32, -0.08], [0.33, 0.10], [0.18, 0.10]], agM, INK, 0.034);
  drawDiamond(ctx, 0.25, 0.16, 0.052, 0.072, cyM, INK, 0.022);
  // Swept duelist crossguard
  shadedPoly(ctx, [[0.08, -0.11], [0.46, -0.14], [0.50, -0.05], [0.26, -0.01], [0.06, -0.04]], agL, agM, agS, INK, 0.032);

  // Twin curved space-time blade pointing upward (-Y) with slight outward sweep
  const spineTrace = (c) => {
    c.moveTo(0.20, -0.09);
    c.quadraticCurveTo(0.14, -0.56, 0.30, -1.06);
    c.lineTo(0.35, -0.62);
    c.quadraticCurveTo(0.31, -0.30, 0.31, -0.09);
    c.closePath();
  };
  pathFillStroke(ctx, spineTrace, makeLinearGrad(ctx, 0.14, -1.06, 0.36, -0.09, irL, irM, irS), INK, 0.038);

  // Prismatic cutting edge (magenta / crimson enraged / dim slate recovery)
  const edgeTrace = (c) => {
    c.moveTo(0.31, -0.09);
    c.quadraticCurveTo(0.31, -0.30, 0.35, -0.62);
    c.lineTo(0.30, -1.06);
    c.quadraticCurveTo(0.50, -0.66, 0.44, -0.26);
    c.lineTo(0.50, -0.18);
    c.lineTo(0.38, -0.10);
    c.closePath();
  };
  pathFillStroke(ctx, edgeTrace, makeLinearGrad(ctx, 0.30, -1.06, 0.48, -0.10, acL, acM, acD), INK, 0.034);

  if (!flash) {
    // Fuller groove along obsidian spine
    inkLine(ctx, [[0.23, -0.18], [0.22, -0.56], [0.29, -0.90]], INK, 0.020);
    // Electric cyan secondary core filament along active edge
    if (!rec) {
      inkLine(ctx, [[0.38, -0.18], [0.42, -0.54], [0.33, -0.96]], cyL, wind ? 0.030 : 0.022);
    }
    if (wind) {
      drawDiamond(ctx, 0.30, -1.06, 0.068, 0.115, cyL, INK, 0.018);
    } else if (enraged) {
      drawDiamond(ctx, 0.30, -1.06, 0.056, 0.096, acL, INK, 0.018);
    }
  }
  ctx.restore();
}

function drawXSlashArcs(ctx, enraged, acL, acM, acD, cyL, cyM, flash) {
  // Bold crossed X / zigzag dimensional cleave complementing the 4 radial projectiles
  const arcA = (c) => {
    c.moveTo(-1.26, -0.82);
    c.quadraticCurveTo(0.02, -0.44, 1.32, 0.34);
    c.quadraticCurveTo(0.06, -0.18, -1.26, -0.82);
    c.closePath();
  };
  const arcB = (c) => {
    c.moveTo(1.24, -0.86);
    c.quadraticCurveTo(-0.04, -0.44, -1.30, 0.36);
    c.quadraticCurveTo(-0.06, -0.18, 1.24, -0.86);
    c.closePath();
  };

  if (flash) {
    pathFillStroke(ctx, arcA, '#ffffff', INK, 0.032);
    pathFillStroke(ctx, arcB, '#ffffff', INK, 0.032);
    return;
  }

  pathFillStroke(ctx, arcA, enraged ? acM : acM, INK, 0.038);
  pathFillStroke(ctx, arcB, enraged ? acD : cyM, INK, 0.038);

  // Hot white-tinted cores
  ctx.save();
  ctx.beginPath();
  arcA(ctx);
  ctx.clip();
  ctx.beginPath();
  ctx.moveTo(-1.14, -0.76);
  ctx.quadraticCurveTo(0.02, -0.36, 1.20, 0.28);
  ctx.strokeStyle = acL;
  ctx.lineWidth = enraged ? 0.065 : 0.048;
  ctx.stroke();
  ctx.restore();
  pathFillStroke(ctx, arcA, null, INK, 0.026);

  ctx.save();
  ctx.beginPath();
  arcB(ctx);
  ctx.clip();
  ctx.beginPath();
  ctx.moveTo(1.12, -0.80);
  ctx.quadraticCurveTo(-0.04, -0.36, -1.18, 0.30);
  ctx.strokeStyle = enraged ? acL : cyL;
  ctx.lineWidth = enraged ? 0.065 : 0.048;
  ctx.stroke();
  ctx.restore();
  pathFillStroke(ctx, arcB, null, INK, 0.026);

  // Sharp flash diamonds at the crossing center & tips
  drawDiamond(ctx, -0.02, -0.38, enraged ? 0.14 : 0.11, enraged ? 0.20 : 0.16, '#ffffff', INK, 0.020);
  drawDiamond(ctx, 1.24, -0.84, 0.065, 0.105, enraged ? acL : cyL, INK, 0.018);
  drawDiamond(ctx, -1.24, -0.80, 0.065, 0.105, acL, INK, 0.018);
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

  const phase = fc * animationFrequency;
  const waveA = dead ? 0 : Math.sin(phase);
  const waveB = dead ? 0 : Math.cos(phase);

  // Agile duelist choreography
  const bodyTx = dead ? 0 : (wind ? -0.06 : (strike ? 0.06 : (rec ? -0.08 : waveB * 0.03)));
  const bodyTy = dead ? 0 : (wind ? 0.12 : (strike ? -0.04 : (rec ? 0.14 : (enraged ? -0.05 + waveA * 0.05 : waveA * 0.065))));
  const bodyTilt = dead ? 0 : (wind ? -0.10 : (strike ? 0.08 : (rec ? -0.14 : waveB * 0.035)));

  const [aiL, aiM, aiS] = flashRamp(flash, ...ARMOR_INDIGO);
  const [irL, irM, irS] = flashRamp(flash, ...ARMOR_OBSIDIAN);
  const [agL, agM, agS] = flashRamp(flash, ...SILVER_RIM);
  const [svL, svM, svS] = flashRamp(flash, ...SCARF_VOID);
  const rawAcc = rec ? RIFT_DIM : (enraged ? RIFT_CRIM : RIFT_MAG);
  const rawCy = rec ? RIFT_DIM : (enraged ? RIFT_CRIM : RIFT_CYAN);
  const [acL, acM, acD] = flashRamp(flash, ...rawAcc);
  const [cyL, cyM, cyD] = flashRamp(flash, ...rawCy);
  const colors = { irL, irM, irS, agL, agM, agS, acL, acM, acD, cyL, cyM, cyD };

  beginSkin(ctx, e);

  // 1. Broken spatial warp-arc shadow & floating rift prisms (skip in RECOVERY/flash)
  if (!flash && !dead && !rec) {
    ctx.save();
    ctx.strokeStyle = cyD;
    ctx.lineWidth = 0.024;
    ctx.beginPath();
    ctx.ellipse(0, 0.98, enraged ? 0.72 : 0.62, 0.11, 0, -0.35 + waveA * 0.2, 2.25 + waveA * 0.2);
    ctx.stroke();
    ctx.strokeStyle = acD;
    ctx.beginPath();
    ctx.ellipse(0, 0.98, enraged ? 0.72 : 0.62, 0.11, 0, 2.75 + waveA * 0.2, 5.45 + waveA * 0.2);
    ctx.stroke();
    drawDiamond(ctx, -0.78, 0.68 + waveA * 0.08, 0.044, 0.072, cyM, INK, 0.018);
    drawDiamond(ctx, 0.76, 0.52 - waveB * 0.08, 0.042, 0.068, acM, INK, 0.018);
    ctx.restore();
  }

  ctx.save();
  ctx.translate(bodyTx, bodyTy);
  ctx.rotate(bodyTilt);

  // 2. Angular crimson spatial-shard halo when ENRAGED (zero blurry glow!)
  if (enraged && !flash && !dead) {
    ctx.save();
    const hcx = 0, hcy = -0.66, hr = strike ? 0.74 : 0.64;
    ctx.strokeStyle = acD;
    ctx.lineWidth = 0.056;
    ctx.beginPath();
    ctx.arc(hcx, hcy, hr, -Math.PI * 0.88, -Math.PI * 0.12);
    ctx.stroke();
    ctx.strokeStyle = acM;
    ctx.lineWidth = 0.026;
    ctx.beginPath();
    ctx.arc(hcx, hcy, hr, -Math.PI * 0.88, -Math.PI * 0.12);
    ctx.stroke();

    for (const a of [-2.55, -2.02, -1.57, -1.12, -0.58]) {
      const rIn = hr - 0.02;
      const rOut = hr + (strike ? 0.26 : 0.19);
      const px = hcx + Math.cos(a) * rIn;
      const py = hcy + Math.sin(a) * rIn;
      const tx = hcx + Math.cos(a) * rOut;
      const ty = hcy + Math.sin(a) * rOut;
      const nx = -Math.sin(a) * 0.05;
      const ny = Math.cos(a) * 0.05;
      poly(ctx, [[px - nx, py - ny], [tx, ty], [px + nx, py + ny]], acL, INK, 0.020);
    }
    ctx.restore();
  }

  // 3. Two torn astral scarf ribbons streaming behind shoulders (-X)
  const scWave1 = strike ? -0.10 : (rec ? 0.20 : waveA * 0.16);
  const scWave2 = strike ? 0.06 : (rec ? 0.26 : -waveB * 0.14);
  const scStretch = strike ? 0.22 : (rec ? -0.18 : 0);

  const ribbonTop = (c) => {
    c.moveTo(-0.22, -0.44);
    c.quadraticCurveTo(-0.78 - scStretch * 0.4, -0.54 + scWave1 * 0.6, -1.36 - scStretch, -0.34 + scWave1);
    c.quadraticCurveTo(-0.92 - scStretch * 0.3, -0.16 + scWave1 * 0.6, -0.26, -0.20);
    c.closePath();
  };
  pathFillStroke(ctx, ribbonTop, makeLinearGrad(ctx, -0.22, -0.52, -1.42, -0.18, svL, svM, svS), INK, 0.044);

  const ribbonLow = (c) => {
    c.moveTo(-0.24, -0.32);
    c.quadraticCurveTo(-0.74 - scStretch * 0.3, -0.10 + scWave2 * 0.5, -1.24 - scStretch * 0.85, 0.18 + scWave2);
    c.quadraticCurveTo(-0.80 - scStretch * 0.2, 0.24 + scWave2 * 0.5, -0.22, -0.06);
    c.closePath();
  };
  pathFillStroke(ctx, ribbonLow, makeLinearGrad(ctx, -0.22, -0.30, -1.28, 0.24, svM, svS, '#0a0317'), INK, 0.044);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    ribbonTop(ctx);
    ctx.clip();
    inkLine(ctx, [[-0.36, -0.38], [-0.88, -0.38 + scWave1 * 0.6], [-1.30, -0.30 + scWave1]], cyM, 0.022);
    ctx.restore();
    pathFillStroke(ctx, ribbonTop, null, INK, 0.044);

    ctx.save();
    ctx.beginPath();
    ribbonLow(ctx);
    ctx.clip();
    inkLine(ctx, [[-0.36, -0.20], [-0.84, 0.04 + scWave2 * 0.55], [-1.18, 0.16 + scWave2]], acM, 0.020);
    ctx.restore();
    pathFillStroke(ctx, ribbonLow, null, INK, 0.044);
  }

  // 4. Articulated swordsman legs with tapered sabatons (rear dark, front lit)
  // Rear leg (-X)
  shadedPoly(ctx, [[-0.28, 0.18], [-0.04, 0.22], [-0.28, 0.56], [-0.50, 0.48]], irM, irS, '#090910', INK, 0.044);
  shadedPoly(ctx, [[-0.48, 0.46], [-0.28, 0.52], [-0.46, 0.84], [-0.64, 0.82]], irL, irM, irS, INK, 0.044);
  // Rear sabaton boot
  shadedPoly(ctx, [[-0.66, 0.78], [-0.44, 0.78], [-0.42, 0.88], [-0.82, 0.88]], irM, irS, '#090910', INK, 0.040);
  // Knee guard (rear)
  poly(ctx, [[-0.42, 0.42], [-0.24, 0.48], [-0.34, 0.58], [-0.52, 0.52]], agM, INK, 0.030);

  // Front leg (+X)
  shadedPoly(ctx, [[0.04, 0.20], [0.28, 0.16], [0.42, 0.52], [0.20, 0.56]], aiL, aiM, aiS, INK, 0.044);
  shadedPoly(ctx, [[0.20, 0.50], [0.42, 0.48], [0.56, 0.82], [0.34, 0.86]], irL, irM, irS, INK, 0.044);
  // Front sabaton boot
  shadedPoly(ctx, [[0.32, 0.78], [0.56, 0.78], [0.74, 0.88], [0.30, 0.88]], irL, irM, irS, INK, 0.040);
  inkLine(ctx, [[0.46, 0.81], [0.66, 0.86]], agM, 0.020);
  // Knee guard (front)
  poly(ctx, [[0.18, 0.44], [0.40, 0.40], [0.48, 0.52], [0.26, 0.56]], agL, INK, 0.030);

  // Pointed waist tassets (duelist hip armor flaps)
  shadedPoly(ctx, [[-0.34, 0.12], [-0.06, 0.18], [-0.14, 0.48], [-0.40, 0.36]], aiM, aiS, irS, INK, 0.040);
  shadedPoly(ctx, [[0.06, 0.18], [0.34, 0.12], [0.42, 0.36], [0.14, 0.48]], aiL, aiM, aiS, INK, 0.040);

  // 5. Tapered gothic V-cuirass with clipped facets & runic belt
  const torsoTrace = (c) => {
    c.moveTo(-0.42, -0.46);
    c.lineTo(0.0, -0.52);
    c.lineTo(0.42, -0.46);
    c.lineTo(0.32, 0.12);
    c.lineTo(0.0, 0.26);
    c.lineTo(-0.32, 0.12);
    c.closePath();
  };
  pathFillStroke(ctx, torsoTrace, makeLinearGrad(ctx, -0.42, -0.52, 0.42, 0.26, aiL, aiM, aiS), INK, 0.052);

  ctx.save();
  ctx.beginPath();
  torsoTrace(ctx);
  ctx.clip();
  // Darkened right-side armor plane for crisp directional lighting
  poly(ctx, [[-0.44, -0.52], [-0.08, -0.52], [-0.02, 0.28], [-0.40, 0.20]], aiS, null, 0);
  // Subtle geometric chest seam & central energy core slit
  inkLine(ctx, [[-0.36, -0.26], [0.0, -0.14], [0.36, -0.26]], agM, 0.024);
  inkLine(ctx, [[0.0, -0.44], [0.0, 0.16]], INK, 0.026);
  if (!flash) {
    drawDiamond(ctx, 0.0, -0.20, 0.085, 0.135, irS, agM, 0.024);
    drawDiamond(ctx, 0.0, -0.20, 0.046, 0.078, rec ? acM : cyL, INK, 0.016);
  }
  ctx.restore();
  pathFillStroke(ctx, torsoTrace, null, INK, 0.050);

  // Segmented runic belt with silver diamond buckle
  shadedPoly(ctx, [[-0.34, 0.08], [0.34, 0.08], [0.30, 0.22], [-0.30, 0.22]], irL, irM, irS, INK, 0.042);
  drawDiamond(ctx, 0.0, 0.15, 0.10, 0.09, agL, INK, 0.026);
  drawDiamond(ctx, 0.0, 0.15, 0.045, 0.042, acM, INK, 0.014);

  // Pointed silver-trimmed laminated pauldrons
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    const pTrace = (c) => {
      c.moveTo(0.24, -0.50);
      c.lineTo(0.58, -0.58);
      c.lineTo(0.68, -0.34);
      c.lineTo(0.46, -0.18);
      c.lineTo(0.26, -0.26);
      c.closePath();
    };
    pathFillStroke(ctx, pTrace, makeLinearGrad(ctx, 0.24, -0.58, 0.68, -0.18, side < 0 ? aiM : aiL, aiM, aiS), INK, 0.044);
    if (!flash) {
      inkLine(ctx, [[0.32, -0.44], [0.58, -0.48]], agL, 0.022);
      inkLine(ctx, [[0.34, -0.34], [0.62, -0.36]], agM, 0.020);
    }
    ctx.restore();
  }

  // 6. Sculpted split-crest gothic helm & beveled visor with glowing V-slit eye
  const helmTilt = wind ? 0.10 : (rec ? 0.18 : (strike ? -0.06 : waveA * 0.025));
  ctx.save();
  ctx.translate(0.02, -0.48);
  ctx.rotate(helmTilt);

  // High scarf collar wrap
  shadedPoly(ctx, [[-0.28, -0.02], [0.28, -0.02], [0.24, 0.12], [-0.24, 0.12]], svL, svM, svS, INK, 0.042);

  // Split dimensional crown horns / swept helm crest
  const helmTrace = (c) => {
    c.moveTo(-0.32, -0.08);
    c.lineTo(-0.36, -0.54);
    c.lineTo(-0.20, -0.78);
    c.lineTo(-0.04, -0.52);
    c.lineTo(0.18, -0.84);
    c.lineTo(0.32, -0.50);
    c.lineTo(0.34, -0.16);
    c.lineTo(0.08, 0.02);
    c.lineTo(-0.18, -0.02);
    c.closePath();
  };
  pathFillStroke(ctx, helmTrace, makeLinearGrad(ctx, -0.34, -0.84, 0.34, 0.02, aiL, aiM, aiS), INK, 0.050);

  // Clipped crest bevels & silver trim
  ctx.save();
  ctx.beginPath();
  helmTrace(ctx);
  ctx.clip();
  poly(ctx, [[-0.38, -0.86], [-0.04, -0.86], [-0.02, 0.04], [-0.38, 0.04]], aiS, null, 0);
  inkLine(ctx, [[-0.20, -0.74], [-0.14, -0.42]], agM, 0.024);
  inkLine(ctx, [[0.18, -0.78], [0.16, -0.42]], agL, 0.024);
  ctx.restore();
  pathFillStroke(ctx, helmTrace, null, INK, 0.048);

  // Dark beveled visor plate
  const visorTrace = (c) => {
    c.moveTo(-0.18, -0.40);
    c.lineTo(0.32, -0.42);
    c.lineTo(0.28, -0.18);
    c.lineTo(0.04, -0.12);
    c.lineTo(-0.16, -0.22);
    c.closePath();
  };
  pathFillStroke(ctx, visorTrace, flash ? '#c8e5ff' : '#0b0816', INK, 0.036);

  // Glowing sharp V-slit eye
  if (rec) {
    inkLine(ctx, [[-0.08, -0.30], [0.08, -0.25], [0.24, -0.31]], acM, 0.034);
  } else {
    inkLine(ctx, [[-0.10, -0.31], [0.08, -0.24], [0.26, -0.32]], acM, 0.058);
    inkLine(ctx, [[-0.06, -0.30], [0.08, -0.25], [0.23, -0.31]], cyL, 0.026);
  }

  // Tiny floating rift diamond inside the split crown gap
  if (!flash && !rec) {
    drawDiamond(ctx, 0.0, -0.66 + waveA * 0.03, 0.042, 0.068, cyL, INK, 0.016);
  }
  ctx.restore();

  // 7. Twin curved space-time blades (distinct poses per state!)
  for (const side of [-1, 1]) {
    let tx = side * 0.42;
    let ty = -0.18;
    let rot;

    if (rec) {
      // Slumped, lowered blades exposing vulnerability
      tx = side * 0.46;
      ty = -0.02;
      rot = side * 1.18;
    } else if (wind) {
      // Scissor-crossed blades charging across chest before teleport
      tx = side * 0.28;
      ty = -0.14;
      rot = side * -0.52;
    } else if (strike) {
      // Wide sweeping X-cleave follow-through
      tx = side * 0.56;
      ty = -0.20;
      rot = side * (enraged ? 1.14 : 1.04);
    } else if (enraged) {
      // Aggressive flared guard stance
      tx = side * 0.48;
      ty = -0.22 + waveA * 0.04;
      rot = side * (0.28 + waveB * 0.10);
    } else {
      // Fluid counter-balanced duelist idle wave
      tx = side * 0.44;
      ty = -0.18 + (side > 0 ? waveA : -waveA) * 0.055;
      rot = side * (0.14 + (side > 0 ? waveB : -waveB) * 0.14);
    }

    ctx.save();
    ctx.translate(tx, ty);
    ctx.rotate(rot);
    drawQuantumBlade(ctx, side, colors, wind, rec, enraged, flash);
    ctx.restore();
  }

  // 8. Baked crossed X / zigzag slash arcs during STRIKE / ENRAGED_STRIKE
  if (strike && !dead) {
    drawXSlashArcs(ctx, enraged, acL, acM, acD, cyL, cyM, flash);
  }

  // 9. Recovery dissipation shards when vulnerable
  if (rec && !flash && !dead) {
    drawDiamond(ctx, 0.24, -1.04, 0.042, 0.062, acM, INK, 0.016);
    drawDiamond(ctx, -0.34, -0.92, 0.036, 0.054, acD, INK, 0.016);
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
