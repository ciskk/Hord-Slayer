/**
 * love-app/tools/skins/minibosses/voidPrecursor.mjs
 * #40 — Precursor do Vazio (VOID_PRECURSOR) — Miniboss — Lote 8 (6/7)
 * COMPLETE SILHOUETTE REDESIGN — Neo-Arcane / Gothic Ink ("Sombra dos Fins dos Tempos"):
 * Replaces the unreadable legacy boxy-tube ghost with an unmistakable 3/4 floating
 * Fallen Abyssal Seraph / Void Prophet (echoing Boss 4: Soberano do Abismo):
 * - Distinct horned obsidian/silver helm-mask with twin lunar crescent horns, thin broken
 *   eclipse halo, and one large centered cosmic vertical eye (immediately reads as a face!)
 * - Four sweeping angular eclipse wings fanning behind the shoulders (instant herald silhouette)
 * - Clear anatomical hierarchy: neck -> silver-trimmed broad pauldrons -> tapered V-cuirass
 *   -> cinched runic belt -> flowing pointed purple-velvet skirt (no legs, floating in void)
 * - Two clearly separated arms: rear left conjuring hand raised behind/outward (both arms
 *   frame the orb on WINDUP!), front right arm palm-up levitating a miniature black hole
 *   with tilted 3D accretion disk directly above the open hand
 * - 7 distinct combat states + fluid 4-frame Bestiary HD (0 extra slots -> 124/128!)
 *
 * Envelope guardrail: baseRadius=27, MB_CELL=256, prefScale=2.1481, maxHalf=116 px (2.000 R).
 * All pixels stay strictly inside X ∈ [-1.62, +1.68], Y ∈ [-1.52, +1.36] on page 2.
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

export const animationFrequency = 0.075;

const ROBE_VELVET = ['#7d3cc2', '#3e146b', '#160626'];
const ROBE_SHADOW = ['#3a1360', '#19062e', '#080212'];
const ARMOR_OBSIDIAN = ['#5e6078', '#2a2a3d', '#10101a'];
const SILVER_PALE = ['#e8e3f5', '#a69cc2', '#52496b'];
const STAR_MAG = ['#ffe0ff', '#eb6bff', '#8c19b8'];
const STAR_CYAN = ['#e0f8ff', '#8ee6ff', '#277fa8'];
const RIFT_CRIM = ['#ffdbe0', '#ff3658', '#8f0b22'];
const RIFT_DIM = ['#686478', '#3c384a', '#1e1b29'];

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

function drawWingBlade(ctx, side, scaleX, baseAngle, len, width, colors, enraged, rec, flash) {
  const { aoL, aoM, aoS, agL, acL, acM, acD, cyM } = colors;
  ctx.save();
  ctx.translate(side * 0.22, -0.34);
  ctx.rotate(baseAngle);
  ctx.scale(scaleX, 1);

  const trace = (c) => {
    c.moveTo(0, -width * 0.28);
    c.quadraticCurveTo(len * 0.48, -width * 0.92, len, -width * 0.16);
    c.quadraticCurveTo(len * 0.62, width * 0.34, len * 0.30, width * 0.48);
    c.lineTo(0, width * 0.18);
    c.closePath();
  };
  pathFillStroke(
    ctx,
    trace,
    makeLinearGrad(ctx, 0, -width * 0.85, len, width * 0.48, aoL, aoM, aoS),
    INK,
    0.044
  );

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    trace(ctx);
    ctx.clip();
    // Crisp obsidian feather rib & glowing leading edge
    inkLine(ctx, [[0.08, -width * 0.04], [len * 0.56, -width * 0.34], [len * 0.92, -width * 0.12]], rec ? acD : (enraged ? acL : cyM), 0.028);
    inkLine(ctx, [[0.14, width * 0.18], [len * 0.46, width * 0.14], [len * 0.72, -width * 0.02]], rec ? INK_SOFT : acM, 0.020);
    inkLine(ctx, [[0.06, -width * 0.24], [len * 0.44, -width * 0.70]], agL, 0.018);
    ctx.restore();
    pathFillStroke(ctx, trace, null, INK, 0.042);
  }
  ctx.restore();
}

function drawEclipseHalo(ctx, cx, cy, r, enraged, rec, colors, flash) {
  if (flash) return;
  const { acL, acM, acD, agM } = colors;
  ctx.save();
  // Thin crisp broken eclipse ring behind head
  ctx.strokeStyle = rec ? acD : (enraged ? acM : agM);
  ctx.lineWidth = enraged ? 0.044 : 0.032;
  ctx.beginPath();
  ctx.arc(cx, cy, r, -Math.PI * 0.94, -Math.PI * 0.06);
  ctx.stroke();

  if (!rec) {
    ctx.strokeStyle = enraged ? acL : acM;
    ctx.lineWidth = 0.022;
    ctx.beginPath();
    ctx.arc(cx, cy, r * 0.84, -Math.PI * 0.78, -Math.PI * 0.22);
    ctx.stroke();
  }

  if (enraged) {
    // Sharp crimson radial crown spikes
    for (const a of [-2.52, -2.04, -1.57, -1.10, -0.62]) {
      const px = cx + Math.cos(a) * (r - 0.01);
      const py = cy + Math.sin(a) * (r - 0.01);
      const tx = cx + Math.cos(a) * (r + 0.16);
      const ty = cy + Math.sin(a) * (r + 0.16);
      const nx = -Math.sin(a) * 0.044;
      const ny = Math.cos(a) * 0.044;
      poly(ctx, [[px - nx, py - ny], [tx, ty], [px + nx, py + ny]], acL, INK, 0.018);
    }
  }
  ctx.restore();
}

function drawSingularity(ctx, cx, cy, r, phase, wind, strike, rec, enraged, colors, flash) {
  const { acL, acM, acD, cyL, cyM } = colors;
  const diskTilt = -0.36 + Math.sin(phase) * 0.08;
  const diskRx = r * (strike ? 2.15 : (wind ? 1.88 : 1.78));
  const diskRy = r * 0.46;

  ctx.save();
  ctx.translate(cx, cy);

  if (rec) {
    drawDiamond(ctx, 0, 0, r * 0.62, r * 0.82, acM, INK, 0.032);
    drawDiamond(ctx, 0, 0, r * 0.24, r * 0.36, acD, null, 0);
    ctx.restore();
    return;
  }

  // Back half of tilted 3D accretion disk
  if (!flash) {
    ctx.save();
    ctx.rotate(diskTilt);
    ctx.beginPath();
    ctx.ellipse(0, 0, diskRx, diskRy, 0, Math.PI, Math.PI * 2);
    ctx.strokeStyle = acD;
    ctx.lineWidth = r * 0.30;
    ctx.stroke();
    ctx.strokeStyle = acM;
    ctx.lineWidth = r * 0.16;
    ctx.stroke();
    ctx.restore();
  }

  // Void black hole core + crisp photon rim
  ctx.beginPath();
  ctx.arc(0, 0, r, 0, Math.PI * 2);
  ctx.fillStyle = flash ? '#ffffff' : '#06020d';
  ctx.fill();
  ctx.lineWidth = flash ? 0.040 : 0.046;
  ctx.strokeStyle = flash ? INK : acM;
  ctx.stroke();

  if (!flash) {
    ctx.beginPath();
    ctx.arc(0, 0, r * 0.88, -0.7, 2.3);
    ctx.strokeStyle = enraged ? acL : cyL;
    ctx.lineWidth = 0.024;
    ctx.stroke();

    // Front half of tilted 3D accretion disk crossing over sphere
    ctx.save();
    ctx.rotate(diskTilt);
    ctx.beginPath();
    ctx.ellipse(0, 0, diskRx, diskRy, 0, 0, Math.PI);
    ctx.strokeStyle = INK;
    ctx.lineWidth = r * 0.32;
    ctx.stroke();
    ctx.strokeStyle = acM;
    ctx.lineWidth = r * 0.21;
    ctx.stroke();
    ctx.strokeStyle = acL;
    ctx.lineWidth = r * 0.09;
    ctx.stroke();
    ctx.beginPath();
    ctx.ellipse(0, 0, diskRx * 0.82, diskRy * 0.70, 0, 0.25, Math.PI - 0.25);
    ctx.strokeStyle = enraged ? '#ffffff' : cyM;
    ctx.lineWidth = 0.022;
    ctx.stroke();
    ctx.restore();

    // Orbiting tiny diamond shards
    const oAng = phase * 1.4;
    drawDiamond(ctx, Math.cos(oAng) * (r * 1.62), Math.sin(oAng) * (r * 0.62), 0.036, 0.058, enraged ? acL : cyL, INK, 0.015);
    drawDiamond(ctx, Math.cos(oAng + Math.PI) * (r * 1.48), Math.sin(oAng + Math.PI) * (r * 0.56), 0.032, 0.050, acL, INK, 0.015);

    if (wind) {
      for (const a of [-0.95, -0.32, 0.32, 0.95]) {
        inkLine(ctx, [[Math.cos(a) * (r * 2.05), Math.sin(a) * (r * 2.05)], [Math.cos(a) * (r * 1.24), Math.sin(a) * (r * 1.24)]], cyL, 0.026);
      }
    } else if (strike) {
      ctx.beginPath();
      ctx.arc(0, 0, r * 1.42, -Math.PI * 0.68, Math.PI * 0.68);
      ctx.strokeStyle = acL;
      ctx.lineWidth = 0.034;
      ctx.stroke();
    }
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

  const phase = fc * animationFrequency;
  const waveA = dead ? 0 : Math.sin(phase);
  const waveB = dead ? 0 : Math.cos(phase);

  // Clear solemn levitation choreography
  const bodyTx = dead ? 0 : (wind ? -0.05 : (strike ? 0.06 : (rec ? -0.06 : waveB * 0.02)));
  const bodyTy = dead ? 0 : (wind ? -0.02 : (strike ? -0.08 : (rec ? 0.16 : (enraged ? -0.06 + waveA * 0.055 : waveA * 0.07))));
  const bodyTilt = dead ? 0 : (wind ? 0.06 : (strike ? 0.08 : (rec ? -0.14 : waveB * 0.025)));

  const [rvL, rvM, rvS] = flashRamp(flash, ...ROBE_VELVET);
  const [rsL, rsM, rsS] = flashRamp(flash, ...ROBE_SHADOW);
  const [aoL, aoM, aoS] = flashRamp(flash, ...ARMOR_OBSIDIAN);
  const [agL, agM, agS] = flashRamp(flash, ...SILVER_PALE);
  const rawAcc = rec ? RIFT_DIM : (enraged ? RIFT_CRIM : STAR_MAG);
  const [acL, acM, acD] = flashRamp(flash, ...rawAcc);
  const [cyL, cyM] = flashRamp(flash, ...STAR_CYAN);
  const colors = { rvL, rvM, rvS, rsL, rsM, rsS, aoL, aoM, aoS, agL, agM, agS, acL, acM, acD, cyL, cyM };

  beginSkin(ctx, e);

  // 1. Subtle broken gravitational rings beneath floating robe (zero flat grey disc)
  if (!flash && !dead && !rec) {
    ctx.save();
    ctx.strokeStyle = acD;
    ctx.lineWidth = 0.024;
    ctx.beginPath();
    ctx.ellipse(0, 1.24, enraged ? 0.72 : 0.60, 0.10, 0, -0.4 + waveA * 0.2, 2.3 + waveA * 0.2);
    ctx.stroke();
    ctx.beginPath();
    ctx.ellipse(0, 1.24, enraged ? 0.72 : 0.60, 0.10, 0, 2.7 + waveA * 0.2, 5.2 + waveA * 0.2);
    ctx.stroke();
    drawDiamond(ctx, -0.58, 1.16 + waveA * 0.05, 0.036, 0.058, acM, INK, 0.016);
    drawDiamond(ctx, 0.56, 1.14 - waveB * 0.05, 0.032, 0.052, enraged ? acL : cyL, INK, 0.016);
    ctx.restore();
  }

  ctx.save();
  ctx.translate(bodyTx, bodyTy);
  ctx.rotate(bodyTilt);

  // 2. Four angular abyssal eclipse wings fanning behind shoulders (echoes Boss 4!)
  const wFlap = rec ? 0.52 : (strike ? -0.26 : (wind ? 0.18 : waveA * 0.10));
  // Rear/left upper & lower wing blades (-X)
  drawWingBlade(ctx, -1, -1, -0.28 - wFlap, strike ? 1.18 : 1.04, 0.34, colors, enraged, rec, flash);
  drawWingBlade(ctx, -1, -1, 0.28 - wFlap * 0.8, strike ? 0.96 : 0.84, 0.28, colors, enraged, rec, flash);
  // Front/right upper & lower wing blades (drawn slightly swept back so arm/orb read cleanly!)
  drawWingBlade(ctx, 1, 1, -0.56 + wFlap, strike ? 0.92 : 0.78, 0.28, colors, enraged, rec, flash);
  drawWingBlade(ctx, 1, 1, -0.06 + wFlap * 0.8, strike ? 0.74 : 0.62, 0.22, colors, enraged, rec, flash);

  // 3. Rear eclipse halo behind horned head
  drawEclipseHalo(ctx, 0.02, -0.88, strike ? 0.54 : 0.48, enraged, rec, colors, flash);

  // 4. Rear/left arm (distinctly separated from torso — raises outward or comes forward on WINDUP)
  ctx.save();
  ctx.translate(-0.34, -0.32);
  const rearArmRot = rec ? 1.15 : (wind ? -0.32 : (strike ? -0.95 : -0.45 + waveB * 0.10));
  ctx.rotate(rearArmRot);
  if (wind) {
    // Raised forward-outward to frame & compress the singularity
    shadedPoly(ctx, [[0, -0.10], [-0.46, -0.16], [-0.50, 0.10], [0, 0.10]], rvM, rsM, rsS, INK, 0.044);
    poly(ctx, [[-0.42, -0.14], [-0.56, -0.12], [-0.58, 0.11], [-0.42, 0.11]], agM, INK, 0.034);
    poly(ctx, [[-0.56, -0.10], [-0.78, -0.16], [-0.62, -0.01]], agL, INK, 0.026);
    poly(ctx, [[-0.57, 0.00], [-0.80, 0.02], [-0.58, 0.08]], acM, INK, 0.024);
  } else {
    // Flowing sleeve + pale silver cuff + raised conjuring hand
    shadedPoly(ctx, [[0, -0.09], [-0.42, -0.12], [-0.50, 0.14], [0, 0.12]], rvM, rsM, rsS, INK, 0.044);
    poly(ctx, [[-0.40, -0.10], [-0.54, -0.09], [-0.56, 0.13], [-0.42, 0.13]], agM, INK, 0.034);
    poly(ctx, [[-0.54, -0.08], [-0.78, -0.20], [-0.60, 0.01]], agL, INK, 0.026);
    poly(ctx, [[-0.55, 0.01], [-0.80, 0.00], [-0.58, 0.07]], acM, INK, 0.024);
    poly(ctx, [[-0.54, 0.08], [-0.70, 0.22], [-0.52, 0.13]], rsL, INK, 0.024);
    if (!flash && !rec) {
      drawDiamond(ctx, -0.80, -0.08 + waveA * 0.04, 0.052, 0.082, enraged ? acL : cyL, INK, 0.016);
    }
  }
  ctx.restore();

  // 5. Flowing pointed abyssal skirt/robe (no legs — clearly floating!)
  const sw1 = dead ? 0 : waveA * 0.10;
  const sw2 = dead ? 0 : -waveB * 0.09;
  const skirtTrace = (c) => {
    c.moveTo(-0.24, 0.14);
    c.lineTo(0.26, 0.14);
    c.quadraticCurveTo(0.46, 0.56, 0.42, 1.04 + sw2);
    c.lineTo(0.18, 0.80);
    c.lineTo(0.02, 1.24 + sw1);
    c.lineTo(-0.18, 0.82);
    c.lineTo(-0.46, 1.06 - sw2);
    c.quadraticCurveTo(-0.46, 0.56, -0.24, 0.14);
    c.closePath();
  };
  pathFillStroke(ctx, skirtTrace, makeLinearGrad(ctx, -0.44, 0.14, 0.44, 1.24, rvL, rvM, rvS), INK, 0.052);

  // Clipped skirt folds + liturgical front stole panel
  ctx.save();
  ctx.beginPath();
  skirtTrace(ctx);
  ctx.clip();
  poly(ctx, [[-0.48, 0.14], [-0.04, 0.14], [-0.14, 1.26], [-0.50, 1.26]], rsM, null, 0);
  // Central silver-bordered stole hanging from waist belt
  shadedPoly(ctx, [[-0.08, 0.14], [0.16, 0.14], [0.12, 1.18], [-0.04, 1.12]], rsL, rsM, rsS, INK_SOFT, 0.022);
  if (!flash) {
    inkLine(ctx, [[-0.04, 0.18], [-0.01, 1.02]], agM, 0.020);
    inkLine(ctx, [[0.12, 0.18], [0.09, 1.04]], agL, 0.020);
    drawDiamond(ctx, 0.04, 0.46, 0.044, 0.072, acM, INK, 0.016);
    drawDiamond(ctx, 0.04, 0.78, 0.036, 0.058, rec ? acD : cyL, INK, 0.016);
  }
  ctx.restore();
  pathFillStroke(ctx, skirtTrace, null, INK, 0.050);

  // 6. Tapered V-torso / ceremonial cuirass + silver belt + broad pointed pauldrons
  const torsoTrace = (c) => {
    c.moveTo(-0.34, -0.44);
    c.lineTo(0.02, -0.50);
    c.lineTo(0.36, -0.42);
    c.lineTo(0.24, 0.16);
    c.lineTo(0.0, 0.22);
    c.lineTo(-0.24, 0.16);
    c.closePath();
  };
  pathFillStroke(ctx, torsoTrace, makeLinearGrad(ctx, -0.34, -0.50, 0.36, 0.22, aoL, aoM, aoS), INK, 0.050);

  ctx.save();
  ctx.beginPath();
  torsoTrace(ctx);
  ctx.clip();
  poly(ctx, [[-0.38, -0.50], [-0.04, -0.50], [-0.02, 0.24], [-0.36, 0.24]], aoS, null, 0);
  inkLine(ctx, [[-0.28, -0.26], [0.02, -0.14], [0.30, -0.24]], agM, 0.022);
  if (!flash) {
    drawDiamond(ctx, 0.04, -0.16, 0.076, 0.116, '#090312', agL, 0.022);
    drawDiamond(ctx, 0.04, -0.16, 0.040, 0.068, rec ? acM : acL, null, 0);
  }
  ctx.restore();
  pathFillStroke(ctx, torsoTrace, null, INK, 0.048);

  // Cinched silver waist belt clearly defining hourglass prophet silhouette
  shadedPoly(ctx, [[-0.26, 0.10], [0.28, 0.10], [0.26, 0.24], [-0.26, 0.24]], aoL, aoM, aoS, INK, 0.040);
  drawDiamond(ctx, 0.02, 0.17, 0.095, 0.088, agL, INK, 0.024);
  drawDiamond(ctx, 0.02, 0.17, 0.042, 0.040, acM, INK, 0.014);

  // Broad pointed silver-trimmed pauldrons separating torso from arms
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    const pTrace = (c) => {
      c.moveTo(0.18, -0.46);
      c.lineTo(0.48, -0.56);
      c.lineTo(0.58, -0.34);
      c.lineTo(0.36, -0.22);
      c.lineTo(0.20, -0.28);
      c.closePath();
    };
    pathFillStroke(ctx, pTrace, makeLinearGrad(ctx, 0.18, -0.56, 0.58, -0.22, side < 0 ? aoM : aoL, aoM, aoS), INK, 0.042);
    if (!flash) {
      inkLine(ctx, [[0.24, -0.42], [0.48, -0.46]], agL, 0.020);
    }
    ctx.restore();
  }

  // Neck gorget collar clearly separating head & shoulders
  shadedPoly(ctx, [[-0.18, -0.56], [0.20, -0.56], [0.24, -0.42], [-0.20, -0.42]], agL, agM, agS, INK, 0.038);

  // 7. Distinct horned obsidian/silver head & one large cosmic vertical eye (100% readable face!)
  const headTilt = rec ? 0.24 : (strike ? 0.06 : (wind ? -0.04 : waveA * 0.025));
  ctx.save();
  ctx.translate(0.02, -0.78);
  ctx.rotate(headTilt);

  // Sweeping twin lunar crescent horns framing the crown
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    const hornTrace = (c) => {
      c.moveTo(0.14, -0.18);
      c.quadraticCurveTo(0.46, -0.28, 0.44, -0.68);
      c.quadraticCurveTo(0.30, -0.42, 0.08, -0.30);
      c.closePath();
    };
    pathFillStroke(ctx, hornTrace, makeLinearGrad(ctx, 0.08, -0.68, 0.46, -0.18, agL, aoL, aoS), INK, 0.040);
    if (!flash) {
      inkLine(ctx, [[0.20, -0.28], [0.38, -0.48]], acM, 0.020);
    }
    ctx.restore();
  }

  // Sculpted tapered helm-mask silhouette (pointed chin, angular temples)
  const headTrace = (c) => {
    c.moveTo(-0.24, -0.16);
    c.lineTo(-0.18, -0.36);
    c.lineTo(0.02, -0.44);
    c.lineTo(0.22, -0.36);
    c.lineTo(0.28, -0.14);
    c.lineTo(0.22, 0.14);
    c.lineTo(0.04, 0.28);
    c.lineTo(-0.18, 0.14);
    c.closePath();
  };
  pathFillStroke(ctx, headTrace, makeLinearGrad(ctx, -0.22, -0.44, 0.28, 0.28, agL, aoL, aoS), INK, 0.048);

  // Dark recessed abyssal face cavity
  const faceTrace = (c) => {
    c.moveTo(-0.14, -0.20);
    c.lineTo(0.18, -0.20);
    c.lineTo(0.21, 0.04);
    c.lineTo(0.04, 0.20);
    c.lineTo(-0.14, 0.06);
    c.closePath();
  };
  pathFillStroke(ctx, faceTrace, flash ? '#c8e5ff' : '#070210', INK, 0.036);

  // Prominent vertical cosmic eye echoing Boss 4 (Abyss Sovereign)
  if (!flash) {
    if (rec) {
      // Closed/dimmed slit during RECOVERY
      inkLine(ctx, [[-0.06, -0.02], [0.14, -0.02]], acM, 0.034);
    } else {
      const ew = enraged ? 0.11 : 0.095;
      const eh = enraged ? 0.15 : 0.135;
      drawDiamond(ctx, 0.04, -0.03, ew * 1.25, eh * 1.1, acD, null, 0);
      drawDiamond(ctx, 0.04, -0.03, ew, eh, acM, INK, 0.018);
      drawDiamond(ctx, 0.04, -0.03, ew * 0.36, eh * 0.78, '#ffffff', null, 0);
    }
    // Fine forehead rune
    drawDiamond(ctx, 0.02, -0.32, 0.032, 0.056, rec ? acD : cyL, INK, 0.014);
  }
  ctx.restore();

  // 8. Front/right arm extended palm-up levitating the miniature black hole singularity
  const singX = rec ? 0.72 : (wind ? 0.86 : (strike ? 0.96 : 0.92));
  const singY = rec ? 0.22 : (wind ? -0.06 : (strike ? -0.10 : -0.16 + waveA * 0.03));
  const singR = rec ? 0.15 : (wind ? 0.22 : (strike ? 0.28 : (enraged ? 0.24 : 0.22)));

  // Ceremonial sleeve & upturned spectral palm directly beneath the levitating black hole
  ctx.save();
  const handX = rec ? 0.66 : (wind ? 0.80 : (strike ? 0.88 : 0.84));
  const handY = rec ? 0.36 : (wind ? 0.24 : (strike ? 0.22 : 0.14 + waveA * 0.03));
  const sleeveTrace = (c) => {
    c.moveTo(0.24, -0.34);
    c.quadraticCurveTo(0.46, 0.10, handX - 0.12, handY + 0.04);
    c.lineTo(handX - 0.08, handY - 0.10);
    c.quadraticCurveTo(0.48, -0.06, 0.34, -0.26);
    c.closePath();
  };
  pathFillStroke(ctx, sleeveTrace, makeLinearGrad(ctx, 0.24, -0.34, handX, handY + 0.06, rvL, rvM, rsS), INK, 0.044);

  // Silver wrist cuff
  shadedPoly(
    ctx,
    [
      [handX - 0.16, handY - 0.10],
      [handX - 0.04, handY - 0.10],
      [handX - 0.02, handY + 0.06],
      [handX - 0.14, handY + 0.06],
    ],
    agL,
    agM,
    agS,
    INK,
    0.034
  );
  // Open palm-up spectral hand cradling the levitating singularity
  poly(ctx, [[handX - 0.04, handY - 0.04], [handX + 0.22, handY - 0.06], [handX + 0.18, handY + 0.08], [handX - 0.04, handY + 0.07]], flash ? '#ffffff' : agL, INK, 0.030);
  poly(ctx, [[handX + 0.16, handY - 0.05], [handX + 0.34, handY - 0.18], [handX + 0.22, handY - 0.01]], flash ? '#ffffff' : acM, INK, 0.022);
  poly(ctx, [[handX + 0.02, handY - 0.04], [handX - 0.04, handY - 0.20], [handX + 0.08, handY - 0.04]], flash ? '#ffffff' : agL, INK, 0.022);
  ctx.restore();

  // Miniature black hole with tilted 3D accretion disk hovering right above the open palm!
  drawSingularity(ctx, singX, singY, singR, phase, wind, strike, rec, enraged, colors, flash);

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
