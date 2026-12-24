/**
 * love-app/tools/skins/minibosses/spectralStalker.mjs
 * #38 — Predador Espectral (SPECTRAL_STALKER) — Miniboss — Lote 8 (4/7)
 * Neo-Arcane / Gothic Ink overhaul ("Ceifador dos Cantos Escuros", facing +X):
 * - Imperial executioner-wraith silhouette: tall draped indigo-abyssal hooded shroud
 *   with clipped shadow folds, trailing ethereal tattered ribbon tails (3 dynamic strips),
 *   laminated dark-iron imperial pauldron with silver trim & runic collar brooch
 * - Cracked bone-porcelain half-mask emerging from the deep hood recess with a vertical
 *   forehead rune and piercing spectral cyan eye (crimson in ENRAGED, dimmed in RECOVERY)
 * - Articulated iron-gauntleted foreground arm wielding a curved astral executioner
 *   kukri/dirk with imperial crossguard, fuller groove & glowing rift edge, plus a
 *   clawed shadowy off-hand balancing the assassin stance
 * - 7 clearly distinct combat poses (CHASE:0..1, WINDUP:0, STRIKE:0, RECOVERY:0,
 *   ENRAGED:0, ENRAGED_STRIKE:0) + fluid 4-frame Bestiary HD (0 extra atlas slots -> 124/128!)
 *
 * Envelope guardrail: baseRadius=22, MB_CELL=256, prefScale=2.6, maxHalf=116 px (2.027 R).
 * All pixels across all 7 frames stay strictly inside X ∈ [-1.68, +1.74], Y ∈ [-1.58, +1.34]
 * so scaleFactor=2.6 locks uniformly on page 1.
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

export const animationFrequency = 0.09;

const SHROUD_VELVET = ['#5f35b8', '#33156b', '#14062b'];
const SHROUD_INNER = ['#29114f', '#15082e', '#080312'];
const IRON_ROYAL = ['#8f9bb8', '#48526b', '#1c202e'];
const SILVER_TRIM = ['#d4dce8', '#8996ad', '#424a5c'];
const MASK_BONE = ['#f0ece1', '#c7bfb0', '#6e685e'];
const RIFT_CYAN = ['#ccfff8', '#22f2df', '#097378'];
const RIFT_CRIM = ['#ffd6dc', '#ff3658', '#8c0d24'];
const RIFT_DIM = ['#687382', '#3c4352', '#1f232e'];

function drawDiamond(ctx, cx, cy, rx, ry, fill, stroke, lw = 0.026) {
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

function drawRiftCrescent(ctx, enraged, acL, acM, acD, flash) {
  // Sharp tapered dimensional slash crescent aligned to the forward kukri sweep
  const outer = enraged
    ? (c) => {
      c.moveTo(0.46, -1.04);
      c.quadraticCurveTo(1.48, -0.78, 1.56, 0.24);
      c.quadraticCurveTo(1.36, 0.66, 0.92, 0.92);
      c.quadraticCurveTo(1.22, 0.44, 1.24, 0.08);
      c.quadraticCurveTo(1.16, -0.56, 0.46, -1.04);
      c.closePath();
    }
    : (c) => {
      c.moveTo(0.56, -0.94);
      c.quadraticCurveTo(1.38, -0.66, 1.44, 0.18);
      c.quadraticCurveTo(1.26, 0.56, 0.88, 0.78);
      c.quadraticCurveTo(1.14, 0.36, 1.16, 0.04);
      c.quadraticCurveTo(1.08, -0.50, 0.56, -0.94);
      c.closePath();
    };

  if (flash) {
    pathFillStroke(ctx, outer, '#ffffff', INK, 0.036);
    return;
  }

  pathFillStroke(ctx, outer, acM, INK, 0.044);

  // Hot inner blade-wake filament (clipped cleanly)
  ctx.save();
  ctx.beginPath();
  outer(ctx);
  ctx.clip();
  ctx.beginPath();
  ctx.moveTo(0.60, -0.90);
  ctx.quadraticCurveTo(1.32, -0.56, 1.38, 0.18);
  ctx.quadraticCurveTo(1.24, 0.48, 0.96, 0.72);
  ctx.strokeStyle = acL;
  ctx.lineWidth = enraged ? 0.09 : 0.068;
  ctx.stroke();

  ctx.beginPath();
  ctx.moveTo(0.70, -0.82);
  ctx.quadraticCurveTo(1.26, -0.50, 1.30, 0.16);
  ctx.strokeStyle = '#ffffff';
  ctx.lineWidth = 0.028;
  ctx.stroke();
  ctx.restore();

  pathFillStroke(ctx, outer, null, INK, 0.032);

  // Secondary jagged echo arc for ENRAGED_STRIKE
  if (enraged) {
    const echo = (c) => {
      c.moveTo(0.28, -1.24);
      c.quadraticCurveTo(1.12, -1.08, 1.48, -0.36);
      c.quadraticCurveTo(1.12, -0.86, 0.28, -1.24);
      c.closePath();
    };
    pathFillStroke(ctx, echo, acD, INK, 0.026);
    drawDiamond(ctx, 1.50, -0.18, 0.09, 0.14, acL, INK, 0.022);
    drawDiamond(ctx, 1.18, 0.86, 0.07, 0.11, acL, INK, 0.02);
  } else {
    drawDiamond(ctx, 1.42, -0.10, 0.065, 0.105, acL, INK, 0.02);
  }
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

  // Clear state choreography offsets & tilts
  const bodyTx = dead ? 0 : (wind ? -0.12 : (strike ? 0.15 : (rec ? -0.10 : waveB * 0.03)));
  const bodyTy = dead ? 0 : (wind ? 0.12 : (strike ? -0.05 : (rec ? 0.16 : (enraged ? -0.08 + waveA * 0.05 : waveA * 0.075))));
  const bodyTilt = dead ? 0 : (wind ? -0.14 : (strike ? 0.18 : (rec ? -0.19 : (enraged ? 0.06 + waveA * 0.03 : waveB * 0.035))));

  const tailStretch = strike ? 0.24 : (wind ? -0.06 : (rec ? -0.14 : 0));
  const tailWave1 = strike ? -0.08 : (rec ? 0.16 : waveA * 0.14);
  const tailWave2 = strike ? 0.04 : (rec ? 0.22 : -waveB * 0.12);
  const tailWave3 = strike ? 0.12 : (rec ? 0.12 : waveA * 0.11 - 0.03);

  const [svL, svM, svS] = flashRamp(flash, ...SHROUD_VELVET);
  const [siL, siM, siS] = flashRamp(flash, ...SHROUD_INNER);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_ROYAL);
  const [agL, agM, agS] = flashRamp(flash, ...SILVER_TRIM);
  const [mkL, mkM, mkS] = flashRamp(flash, ...MASK_BONE);
  const rawRift = rec ? RIFT_DIM : (enraged ? RIFT_CRIM : RIFT_CYAN);
  const [acL, acM, acD] = flashRamp(flash, ...rawRift);

  beginSkin(ctx, e);

  // 1. Contained ethereal rift-ring wisps beneath hem (no flat grey disc!)
  if (!flash && !dead && !rec) {
    ctx.save();
    ctx.beginPath();
    ctx.ellipse(-0.04, 1.15, enraged ? 0.62 : 0.52, 0.085, 0, 0, Math.PI * 2);
    ctx.fillStyle = 'rgba(10, 5, 24, 0.28)';
    ctx.fill();
    ctx.strokeStyle = acD;
    ctx.lineWidth = 0.022;
    ctx.beginPath();
    ctx.ellipse(-0.04, 1.15, enraged ? 0.62 : 0.52, 0.085, 0, -0.4 + waveA * 0.25, 2.3 + waveA * 0.25);
    ctx.stroke();
    ctx.beginPath();
    ctx.ellipse(-0.04, 1.15, enraged ? 0.62 : 0.52, 0.085, 0, 2.8 + waveA * 0.25, 5.2 + waveA * 0.25);
    ctx.stroke();

    drawDiamond(ctx, -0.56, 1.04 + waveA * 0.05, 0.036, 0.062, acM, INK, 0.018);
    drawDiamond(ctx, 0.34, 1.07 - waveB * 0.05, 0.034, 0.056, acL, INK, 0.018);
    if (enraged) {
      drawDiamond(ctx, -0.16, 1.17 + waveB * 0.04, 0.042, 0.068, acL, acD, 0.016);
    }
    ctx.restore();
  }

  ctx.save();
  ctx.translate(bodyTx, bodyTy);
  ctx.rotate(bodyTilt);

  // 2. Sharp geometric crimson rift-halo behind hood when ENRAGED (no blurry glow!)
  if (enraged && !flash && !dead) {
    const hcx = -0.02, hcy = -0.82, hr = strike ? 0.66 : 0.58;
    ctx.save();
    ctx.strokeStyle = acD;
    ctx.lineWidth = 0.065;
    ctx.beginPath();
    ctx.arc(hcx, hcy, hr, -Math.PI * 0.92, -Math.PI * 0.16);
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(hcx, hcy, hr, Math.PI * 0.52, Math.PI * 0.96);
    ctx.stroke();

    ctx.strokeStyle = acM;
    ctx.lineWidth = 0.032;
    ctx.beginPath();
    ctx.arc(hcx, hcy, hr, -Math.PI * 0.92, -Math.PI * 0.16);
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(hcx, hcy, hr, Math.PI * 0.52, Math.PI * 0.96);
    ctx.stroke();

    // Angular crimson spikes around broken halo
    const spikeAngles = [-2.52, -1.96, -1.36, -0.78];
    for (const a of spikeAngles) {
      const rIn = hr - 0.02;
      const rOut = hr + (strike ? 0.24 : 0.18);
      const px = hcx + Math.cos(a) * rIn;
      const py = hcy + Math.sin(a) * rIn;
      const tx = hcx + Math.cos(a) * rOut;
      const ty = hcy + Math.sin(a) * rOut;
      const nx = -Math.sin(a) * 0.055;
      const ny = Math.cos(a) * 0.055;
      poly(ctx, [[px - nx, py - ny], [tx, ty], [px + nx, py + ny]], acL, INK, 0.022);
    }
    ctx.restore();
  }

  // 3. Three dynamic tattered ethereal shroud tails streaming rearward (-X)
  const tailUpper = (c) => {
    c.moveTo(-0.24, -0.18);
    c.quadraticCurveTo(-0.88 - tailStretch * 0.4, -0.02 + tailWave1 * 0.45, -1.48 - tailStretch, 0.16 + tailWave1);
    c.quadraticCurveTo(-0.98 - tailStretch * 0.35, 0.34 + tailWave1 * 0.6, -0.34, 0.26);
    c.closePath();
  };
  pathFillStroke(ctx, tailUpper, makeLinearGrad(ctx, -0.24, -0.18, -1.52, 0.30, svM, siM, siS), INK, 0.048);

  const tailMid = (c) => {
    c.moveTo(-0.28, 0.08);
    c.quadraticCurveTo(-0.82 - tailStretch * 0.3, 0.36 + tailWave2 * 0.45, -1.36 - tailStretch * 0.85, 0.62 + tailWave2);
    c.quadraticCurveTo(-0.86 - tailStretch * 0.25, 0.72 + tailWave2 * 0.55, -0.20, 0.56);
    c.closePath();
  };
  pathFillStroke(ctx, tailMid, makeLinearGrad(ctx, -0.24, 0.08, -1.38, 0.72, siL, siM, siS), INK, 0.048);

  const tailLower = (c) => {
    c.moveTo(-0.22, 0.34);
    c.quadraticCurveTo(-0.56 - tailStretch * 0.2, 0.72 + tailWave3 * 0.4, -0.84 - tailStretch * 0.45, 1.02 + tailWave3);
    c.quadraticCurveTo(-0.46, 0.90 + tailWave3 * 0.35, -0.08, 0.68);
    c.quadraticCurveTo(0.14, 0.88, 0.34, 0.98 - tailWave3 * 0.35);
    c.quadraticCurveTo(0.32, 0.56, 0.22, 0.30);
    c.closePath();
  };
  pathFillStroke(ctx, tailLower, makeLinearGrad(ctx, -0.22, 0.30, 0.34, 1.02, siL, siM, siS), INK, 0.048);

  // Inner tattered indigo streaks clipped on upper tail
  if (!flash) {
    ctx.save();
    ctx.beginPath();
    tailUpper(ctx);
    ctx.clip();
    inkLine(ctx, [[-0.42, -0.02], [-0.95, 0.12 + tailWave1 * 0.5], [-1.42, 0.18 + tailWave1]], svL, 0.024);
    inkLine(ctx, [[-0.48, 0.14], [-0.96, 0.24 + tailWave1 * 0.55]], acD, 0.022);
    ctx.restore();
    pathFillStroke(ctx, tailUpper, null, INK, 0.048);
  }

  // 4. Shadowy off-hand claw balancing the assassin silhouette (clear of cape tails)
  const offHandRot = wind ? 0.42 : (strike ? -0.58 : (rec ? 0.88 : -0.10 + waveA * 0.10));
  const offHandX = strike ? -0.46 : (wind ? -0.34 : -0.40);
  const offHandY = strike ? -0.02 : (rec ? 0.28 : 0.06);
  ctx.save();
  ctx.translate(offHandX, offHandY);
  ctx.rotate(offHandRot);
  // Dark sleeve stub
  shadedPoly(ctx, [[0.08, -0.10], [-0.26, -0.06], [-0.30, 0.09], [0.08, 0.11]], svM, siM, siS, INK, 0.044);
  // Gauntlet cuff
  poly(ctx, [[-0.20, -0.09], [-0.31, -0.08], [-0.33, 0.09], [-0.20, 0.10]], irM, INK, 0.036);
  // 3 tapered shadowy claws
  poly(ctx, [[-0.31, -0.06], [-0.54, -0.14], [-0.34, -0.01]], siL, INK, 0.026);
  poly(ctx, [[-0.32, 0.00], [-0.59, 0.00], [-0.33, 0.05]], acM, INK, 0.026);
  poly(ctx, [[-0.31, 0.06], [-0.49, 0.16], [-0.30, 0.09]], siL, INK, 0.026);
  ctx.restore();

  // 5. Imperial hooded executioner torso / shroud body (flared spectral waist -> hem)
  const torsoTrace = (c) => {
    c.moveTo(-0.36, -0.36);
    c.quadraticCurveTo(0.08, -0.48, 0.42, -0.24);
    c.quadraticCurveTo(0.38, 0.08, 0.48, 0.68);
    c.lineTo(0.18, 0.56);
    c.lineTo(0.02, 0.88);
    c.lineTo(-0.20, 0.58);
    c.lineTo(-0.46, 0.78);
    c.quadraticCurveTo(-0.40, 0.16, -0.36, -0.36);
    c.closePath();
  };
  pathFillStroke(ctx, torsoTrace, makeLinearGrad(ctx, -0.40, -0.44, 0.44, 0.82, svL, svM, svS), INK, 0.054);

  // Clipped drapery folds & silver-trimmed executioner stole on torso
  ctx.save();
  ctx.beginPath();
  torsoTrace(ctx);
  ctx.clip();

  // Inner cast shadow band from hood
  poly(ctx, [[-0.44, -0.44], [0.46, -0.32], [0.42, -0.06], [-0.44, -0.14]], siS, null, 0);

  // Imperial vertical stole panel in center-front
  const stolePts = [[0.06, -0.36], [0.24, -0.34], [0.20, 0.70], [0.02, 0.84], [-0.04, 0.64]];
  shadedPoly(ctx, stolePts, siL, siM, siS, INK_SOFT, 0.026);
  if (!flash) {
    inkLine(ctx, [[0.10, -0.32], [0.06, 0.62]], agM, 0.024);
    inkLine(ctx, [[0.20, -0.30], [0.16, 0.64]], agS, 0.022);
    // Crisp embroidered diamond runes down stole
    drawDiamond(ctx, 0.13, 0.02, 0.042, 0.064, acM, INK, 0.016);
    drawDiamond(ctx, 0.11, 0.28, 0.042, 0.064, acD, INK, 0.016);
    drawDiamond(ctx, 0.09, 0.52, 0.036, 0.056, agL, INK, 0.016);
  }

  // Deep cloth fold shadows (replaces legacy white origami stripes!)
  inkLine(ctx, [[-0.22, -0.18], [-0.28, 0.26], [-0.30, 0.66]], siS, 0.042);
  inkLine(ctx, [[-0.08, -0.16], [-0.14, 0.28], [-0.16, 0.60]], siS, 0.032);
  inkLine(ctx, [[-0.18, -0.10], [-0.22, 0.28]], svL, 0.020);
  inkLine(ctx, [[0.30, -0.12], [0.34, 0.28], [0.28, 0.64]], svL, 0.022);
  ctx.restore();
  pathFillStroke(ctx, torsoTrace, null, INK, 0.052);

  // 6. Laminated dark-iron imperial pauldron & silver-rimmed collar
  const collarPts = [[-0.38, -0.38], [-0.04, -0.46], [0.40, -0.32], [0.46, -0.16], [0.06, -0.16], [-0.34, -0.22]];
  shadedPoly(ctx, collarPts, irL, irM, irS, INK, 0.048);
  inkLine(ctx, [[-0.34, -0.24], [0.06, -0.19], [0.43, -0.19]], agL, 0.024);

  // Rear armored shoulder plate (upper-left lit)
  const pauldronTrace = (c) => {
    c.moveTo(-0.46, -0.18);
    c.quadraticCurveTo(-0.44, -0.44, -0.12, -0.44);
    c.lineTo(0.08, -0.22);
    c.quadraticCurveTo(-0.14, -0.02, -0.44, -0.06);
    c.closePath();
  };
  pathFillStroke(ctx, pauldronTrace, makeLinearGrad(ctx, -0.46, -0.44, 0.06, -0.04, irL, irM, irS), INK, 0.048);
  if (!flash) {
    ctx.save();
    ctx.beginPath();
    pauldronTrace(ctx);
    ctx.clip();
    inkLine(ctx, [[-0.42, -0.26], [-0.02, -0.32]], INK, 0.026);
    inkLine(ctx, [[-0.40, -0.22], [-0.04, -0.27]], agL, 0.020);
    inkLine(ctx, [[-0.44, -0.10], [0.02, -0.18]], agM, 0.024);
    ctx.restore();
    pathFillStroke(ctx, pauldronTrace, null, INK, 0.046);
  }
  // Collar runic clasp brooch
  drawDiamond(ctx, 0.24, -0.20, 0.075, 0.095, agM, INK, 0.028);
  drawDiamond(ctx, 0.24, -0.20, 0.036, 0.052, acL, INK, 0.016);

  // 7. Tall pointed executioner hood with deep recessed void & cracked porcelain half-mask
  const hoodTilt = wind ? 0.14 : (rec ? 0.18 : (strike ? 0.06 : waveA * 0.025));
  ctx.save();
  ctx.translate(0.02, -0.34);
  ctx.rotate(hoodTilt);

  // Outer velvet hood silhouette (dramatic swept Gothic peak)
  const hoodTrace = (c) => {
    c.moveTo(-0.42, -0.02);
    c.quadraticCurveTo(-0.48, -0.66, -0.28, -1.04);
    c.quadraticCurveTo(-0.08, -0.96, 0.24, -0.76);
    c.quadraticCurveTo(0.56, -0.56, 0.62, -0.18);
    c.quadraticCurveTo(0.46, 0.04, 0.18, 0.08);
    c.quadraticCurveTo(-0.18, 0.10, -0.42, -0.02);
    c.closePath();
  };
  pathFillStroke(ctx, hoodTrace, makeLinearGrad(ctx, -0.36, -1.04, 0.56, 0.06, svL, svM, svS), INK, 0.056);

  // Clipped hood folds & silver inner border trim
  ctx.save();
  ctx.beginPath();
  hoodTrace(ctx);
  ctx.clip();
  inkLine(ctx, [[-0.24, -0.96], [-0.14, -0.56], [-0.26, -0.08]], siS, 0.044);
  inkLine(ctx, [[-0.18, -0.92], [-0.04, -0.58]], svL, 0.024);
  inkLine(ctx, [[0.06, -0.82], [0.22, -0.58]], svL, 0.022);
  // Subtle silver hood edge trim
  ctx.beginPath();
  ctx.moveTo(0.24, -0.76);
  ctx.quadraticCurveTo(0.54, -0.56, 0.60, -0.18);
  ctx.strokeStyle = agM;
  ctx.lineWidth = 0.036;
  ctx.stroke();
  ctx.restore();
  pathFillStroke(ctx, hoodTrace, null, INK, 0.052);

  // Deep shadow void opening inside the hood
  const cavityTrace = (c) => {
    c.moveTo(0.06, -0.58);
    c.quadraticCurveTo(0.36, -0.58, 0.50, -0.34);
    c.quadraticCurveTo(0.52, -0.08, 0.28, -0.02);
    c.quadraticCurveTo(0.04, -0.02, -0.02, -0.26);
    c.quadraticCurveTo(-0.04, -0.46, 0.06, -0.58);
    c.closePath();
  };
  pathFillStroke(ctx, cavityTrace, flash ? '#c8e5ff' : '#090412', INK, 0.042);

  // Cracked bone-porcelain executioner half-mask
  const maskTrace = (c) => {
    c.moveTo(0.14, -0.50);
    c.lineTo(0.36, -0.46);
    c.lineTo(0.46, -0.28);
    c.lineTo(0.42, -0.08);
    c.lineTo(0.26, 0.02);
    c.lineTo(0.14, -0.12);
    c.lineTo(0.09, -0.34);
    c.closePath();
  };
  pathFillStroke(ctx, maskTrace, makeLinearGrad(ctx, 0.12, -0.50, 0.44, 0.02, mkL, mkM, mkS), INK, 0.038);

  if (!flash) {
    // Diagonal hairline crack across porcelain cheek
    inkLine(ctx, [[0.20, -0.48], [0.22, -0.36], [0.18, -0.24], [0.23, -0.14]], INK_SOFT, 0.018);
    // Faint vertical forehead executioner rune
    inkLine(ctx, [[0.32, -0.45], [0.32, -0.35]], acD, 0.020);
    // Carved jaw-vent shadow under mask
    inkLine(ctx, [[0.24, -0.08], [0.39, -0.11]], INK, 0.024);
  }

  // Piercing spectral eye slit
  ctx.save();
  poly(ctx, [[0.22, -0.33], [0.43, -0.30], [0.41, -0.20], [0.20, -0.23]], '#0b0614', null, 0);
  if (rec) {
    // Dimmed narrow eye during RECOVERY
    poly(ctx, [[0.25, -0.29], [0.39, -0.27], [0.37, -0.24], [0.24, -0.26]], acM, null, 0);
  } else {
    // Sharp blazing eye slit + hot core glint
    poly(ctx, [[0.23, -0.31], [0.42, -0.28], [0.39, -0.22], [0.22, -0.25]], acM, null, 0);
    poly(ctx, [[0.28, -0.29], [0.39, -0.27], [0.37, -0.24], [0.28, -0.26]], acL, null, 0);
  }
  ctx.restore();

  // Sharp forward-pointing hood beak highlight
  inkLine(ctx, [[-0.26, -1.00], [0.06, -0.82], [0.36, -0.60]], svL, 0.022);
  ctx.restore();

  // 8. Foreground armored gauntlet arm & curved astral executioner kukri/dirk
  const armX = wind ? 0.24 : (strike ? 0.44 : (rec ? 0.26 : 0.34));
  const armY = wind ? -0.10 : (strike ? 0.04 : (rec ? 0.30 : 0.08 + waveA * 0.03));
  const armRot = wind ? -1.08 : (strike ? 0.52 : (rec ? 0.92 : (enraged ? -0.26 + waveB * 0.08 : -0.16 + waveB * 0.07)));

  ctx.save();
  ctx.translate(armX, armY);
  ctx.rotate(armRot);

  // Draped forearm sleeve leading into steel bracer
  shadedPoly(ctx, [[-0.26, -0.07], [0.08, -0.11], [0.10, 0.11], [-0.26, 0.13]], svM, siM, siS, INK, 0.046);
  // Articulated iron bracer & gauntlet cuff
  shadedPoly(ctx, [[0.00, -0.12], [0.20, -0.11], [0.22, 0.11], [0.02, 0.12]], irL, irM, irS, INK, 0.042);
  inkLine(ctx, [[0.09, -0.10], [0.10, 0.10]], agL, 0.022);

  // Pommel with small rift gem + leather-wrapped grip
  drawDiamond(ctx, -0.04, 0.01, 0.06, 0.06, agM, INK, 0.026);
  drawDiamond(ctx, -0.04, 0.01, 0.028, 0.030, acL, INK, 0.014);
  poly(ctx, [[0.02, -0.045], [0.26, -0.045], [0.26, 0.055], [0.02, 0.055]], '#281d38', INK, 0.032);

  // Gauntlet fingers clutching grip
  poly(ctx, [[0.14, -0.08], [0.25, -0.07], [0.26, 0.08], [0.15, 0.08]], irM, INK, 0.032);
  inkLine(ctx, [[0.20, -0.06], [0.20, 0.06]], INK, 0.020);

  // Imperial silver crossguard
  const guardPts = [[0.25, -0.22], [0.32, -0.18], [0.34, 0.0], [0.32, 0.19], [0.25, 0.24], [0.22, 0.0]];
  shadedPoly(ctx, guardPts, agL, agM, agS, INK, 0.036);

  // Curved astral executioner kukri / dirk blade (sleeker swept assassin profile)
  const spineTrace = (c) => {
    c.moveTo(0.32, -0.05);
    c.quadraticCurveTo(0.76, -0.22, 1.24, -0.08);
    c.lineTo(0.88, 0.03);
    c.quadraticCurveTo(0.58, 0.02, 0.32, 0.03);
    c.closePath();
  };
  pathFillStroke(ctx, spineTrace, makeLinearGrad(ctx, 0.32, -0.20, 1.24, 0.04, irL, irM, irS), INK, 0.040);

  // Glowing curved rift belly edge (dimmed in RECOVERY)
  const edgeTrace = (c) => {
    c.moveTo(0.32, 0.03);
    c.quadraticCurveTo(0.58, 0.02, 0.88, 0.03);
    c.lineTo(1.24, -0.08);
    c.quadraticCurveTo(0.90, 0.22, 0.56, 0.17);
    c.lineTo(0.42, 0.08);
    c.lineTo(0.36, 0.12);
    c.closePath();
  };
  pathFillStroke(ctx, edgeTrace, makeLinearGrad(ctx, 0.36, 0.02, 1.20, 0.16, acL, acM, acD), INK, 0.036);

  if (!flash) {
    // Crisp fuller groove along iron spine
    inkLine(ctx, [[0.40, -0.03], [0.74, -0.10], [1.02, -0.06]], INK, 0.022);
    // Razor bright highlight along inner cutting bevel
    if (!rec) {
      inkLine(ctx, [[0.50, 0.09], [0.80, 0.12], [1.14, -0.03]], '#ffffff', wind ? 0.030 : 0.022);
    }
    // Contained rift sparks on WINDUP / ENRAGED
    if (wind) {
      drawDiamond(ctx, 1.24, -0.08, 0.072, 0.120, acL, INK, 0.018);
      drawDiamond(ctx, 0.90, 0.19, 0.046, 0.072, acM, INK, 0.016);
    } else if (enraged && !strike) {
      drawDiamond(ctx, 1.16, -0.10, 0.056, 0.092, acL, INK, 0.018);
    }
  }

  ctx.restore();

  // 9. Recovery dissipation wisps when vulnerable
  if (rec && !flash && !dead) {
    drawDiamond(ctx, 0.18, -0.96, 0.042, 0.062, acM, INK, 0.016);
    drawDiamond(ctx, -0.44, -0.58, 0.036, 0.054, acD, INK, 0.016);
  }

  // 10. Baked crescent slash arc during STRIKE / ENRAGED_STRIKE
  if (strike && !dead) {
    drawRiftCrescent(ctx, enraged, acL, acM, acD, flash);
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
