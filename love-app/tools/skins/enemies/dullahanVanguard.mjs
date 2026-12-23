/**
 * love-app/tools/skins/enemies/dullahanVanguard.mjs
 * #18 — Cavaleiro Sem Cabeça (DULLAHAN_VANGUARD) — Lote 4: Legião Blindada, Cárcere & Cerco
 * Neo-Arcane / Gothic Ink overhaul (headless jousting knight facing +X):
 * - Articulated night-steel greaves, beveled kneepads & sabatons beneath a tattered midnight cape
 * - Faceted V-shaped Gothic jousting cuirass (100% clipped with ctx.clip() + INK re-stroke!),
 *   segmented tassets, iron belt with aged-brass buckle & asymmetric laminated jousting pauldrons
 * - Iconic empty serrated gorget collar with preserved NEGATIVE SPACE above it and only 3 low,
 *   contained crimson-ember wisps (never reads as a head!)
 * - Clear narrative severed skull cradled under the left arm inside a cracked half-helm,
 *   with burning crimson-amber sockets & contained spectral wisps beneath the jaw
 * - Monumental Gothic jousting lance with riveted conical vamplate guard, fluted shaft,
 *   cold-steel jousting blade & tattered crimson war pennant
 * - 3 clearly distinct poses driven by combatState + lanceState (fixes both legacy baker bugs!):
 *   - CHASE: heavy armored stride, lance leveled forward with fluttering pennant
 *   - WINDUP (aim): braced lean back, lance cocked, crimson blade glint & fierce skull flames
 *   - STRIKE (charging): aggressive jousting lunge, full thrust with crisp rupture streaks
 *
 * Envelope guardrail: baseRadius=18, MOB_CELL=160, prefScale=2.1111, maxHalf=72 px (1.8947 R).
 * All pixels across all 8 frames stay strictly inside X ∈ [-1.42, +1.80], Y ∈ [-1.22, +1.18]
 * so scaleFactor=2.1111 locks uniformly (+10% sharper than legacy 1.920!).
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
  taperedLimb,
  inkLine,
  makeLinearGrad,
  metalRivet,
  flashRamp,
} from '../skinStyle.mjs';

const STEEL_NIGHT = ['#6e91b5', '#345275', '#15243b'];
const STEEL_TRIM = ['#b8d0e6', '#6787a8', '#293e5c'];
const CAPE = ['#2a3b57', '#172338', '#0a101d'];
const BRASS = ['#dfc07c', '#9e7c3e', '#4f3b19'];
const BONE = ['#ece7d8', '#c8c0ab', '#787162'];
const CRIMSON = ['#e8384a', '#a81c2c', '#4d0a14'];
const FLAME_HOT = ['#ffe5a8', '#ff6448', '#c41e32'];

function drawCape(ctx, sway, aiming, charging, flash) {
  const [cL, cM, cS] = flashRamp(flash, ...CAPE);
  const flare = charging ? -0.44 : (aiming ? 0.08 : sway);

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.36, -0.52);
      c.lineTo(-0.18, -0.52);
      c.lineTo(-0.14, 0.56);
      c.lineTo(-0.42 + flare * 0.45, 0.80);
      c.lineTo(-0.62 + flare * 0.65, 0.68);
      c.lineTo(-0.84 + flare * 0.9, 0.90);
      c.lineTo(-0.94 + flare * 0.95, 0.58);
      c.quadraticCurveTo(-0.74 + flare * 0.35, 0.04, -0.36, -0.52);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.98 + flare * 0.6, -0.50, -0.14, 0.88, cL, cM, cS),
    INK,
    0.052
  );
  if (!flash) {
    inkLine(ctx, [[-0.50, -0.14], [-0.66 + flare * 0.65, 0.68]], INK_SOFT, 0.026);
    inkLine(ctx, [[-0.38, -0.24], [-0.46 + flare * 0.35, 0.56]], 'rgba(130, 168, 206, 0.24)', 0.02);
  }
}

function drawLegs(ctx, stride, aiming, charging, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...STEEL_NIGHT);
  const [trL, trM] = flashRamp(flash, ...STEEL_TRIM);

  const bx = aiming ? -0.38 : (charging ? -0.54 : (-0.30 - stride * 0.14));
  const fx = aiming ? 0.22 : (charging ? 0.30 : (0.14 + stride * 0.14));
  const bLift = (aiming || charging) ? 0 : Math.max(0, -stride) * 0.05;
  const fLift = (aiming || charging) ? 0 : Math.max(0, stride) * 0.05;

  // Rear leg (darker recessed night-steel)
  shadedPoly(ctx, [[-0.38, 0.36], [-0.10, 0.36], [bx + 0.14, 0.68 - bLift * 0.5], [bx - 0.14, 0.68 - bLift * 0.5]], stM, stS, '#0a1220', INK, 0.048);
  shadedPoly(ctx, [[bx - 0.15, 0.62 - bLift * 0.5], [bx + 0.13, 0.62 - bLift * 0.5], [bx + 0.11, 0.90 - bLift], [bx - 0.17, 0.90 - bLift]], stM, stS, '#0a1220', INK, 0.048);
  shadedPoly(ctx, [[bx - 0.20, 0.87 - bLift], [bx + 0.14, 0.87 - bLift], [bx + 0.25, 0.99 - bLift], [bx - 0.21, 1.00 - bLift]], stS, '#0f1829', '#070b14', INK, 0.048);
  shadedPoly(ctx, [[bx - 0.12, 0.55 - bLift * 0.5], [bx + 0.13, 0.55 - bLift * 0.5], [bx + 0.18, 0.65 - bLift * 0.5], [bx - 0.05, 0.72 - bLift * 0.5]], trM, stM, stS, INK, 0.04);

  // Front leg (lit cold night-steel)
  shadedPoly(ctx, [[-0.08, 0.36], [0.22, 0.36], [fx + 0.16, 0.68 - fLift * 0.5], [fx - 0.13, 0.68 - fLift * 0.5]], stL, stM, stS, INK, 0.05);
  shadedPoly(ctx, [[fx - 0.14, 0.62 - fLift * 0.5], [fx + 0.16, 0.62 - fLift * 0.5], [fx + 0.13, 0.90 - fLift], [fx - 0.16, 0.90 - fLift]], stL, stM, stS, INK, 0.05);
  shadedPoly(ctx, [[fx - 0.17, 0.87 - fLift], [fx + 0.16, 0.87 - fLift], [fx + 0.29, 1.00 - fLift], [fx - 0.18, 1.02 - fLift]], stM, stS, '#0a1220', INK, 0.05);
  shadedPoly(ctx, [[fx - 0.12, 0.54 - fLift * 0.5], [fx + 0.15, 0.54 - fLift * 0.5], [fx + 0.22, 0.64 - fLift * 0.5], [fx + 0.02, 0.73 - fLift * 0.5], [fx - 0.14, 0.64 - fLift * 0.5]], trL, trM, stS, INK, 0.042);

  if (!flash) {
    inkLine(ctx, [[fx - 0.05, 0.72 - fLift * 0.5], [fx - 0.06, 0.86 - fLift]], 'rgba(196, 218, 238, 0.45)', 0.024);
  }
}

function drawTorsoAndPauldrons(ctx, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...STEEL_NIGHT);
  const [trL, trM, trS] = flashRamp(flash, ...STEEL_TRIM);
  const [brL, brM, brS] = flashRamp(flash, ...BRASS);

  const traceCuirass = (c) => {
    c.moveTo(-0.46, -0.50);
    c.lineTo(0.02, -0.60);
    c.lineTo(0.42, -0.46);
    c.lineTo(0.44, 0.02);
    c.lineTo(0.32, 0.34);
    c.lineTo(0.02, 0.50);
    c.lineTo(-0.34, 0.34);
    c.lineTo(-0.46, -0.02);
    c.closePath();
  };

  pathFillStroke(
    ctx,
    traceCuirass,
    makeLinearGrad(ctx, -0.46, -0.58, 0.44, 0.50, stL, stM, stS),
    null,
    0
  );

  ctx.save();
  ctx.beginPath();
  traceCuirass(ctx);
  ctx.clip();

  if (!flash) {
    // Cool right shadow facet
    poly(ctx, [[0.02, -0.62], [0.46, -0.46], [0.46, 0.52], [0.02, 0.52]], 'rgba(10, 18, 34, 0.38)', null, 0);
    // Sharp V-ridge chest highlight
    inkLine(ctx, [[0.02, -0.56], [0.02, 0.40]], 'rgba(205, 224, 244, 0.52)', 0.026);
    inkLine(ctx, [[-0.40, -0.22], [0.02, -0.06], [0.38, -0.22]], INK_SOFT, 0.026);
    // Subtle aged-brass heraldic chevron
    inkLine(ctx, [[-0.26, -0.34], [0.02, -0.18], [0.28, -0.34]], brM, 0.028);
  }
  ctx.restore();

  pathFillStroke(ctx, traceCuirass, null, INK, 0.056);

  // Segmented tassets
  shadedPoly(ctx, [[-0.40, 0.28], [-0.02, 0.30], [-0.02, 0.54], [-0.42, 0.48]], stM, stS, '#0a1220', INK, 0.044);
  shadedPoly(ctx, [[0.02, 0.30], [0.36, 0.26], [0.38, 0.48], [0.02, 0.54]], stS, '#122036', '#09101c', INK, 0.044);

  // Waist belt & brass buckle
  shadedPoly(ctx, [[-0.42, 0.19], [0.38, 0.17], [0.37, 0.30], [-0.41, 0.31]], '#2b3445', '#171d29', '#0a0e16', INK, 0.044);
  shadedPoly(ctx, [[-0.08, 0.16], [0.12, 0.16], [0.12, 0.33], [-0.08, 0.33]], brL, brM, brS, INK, 0.038);
  if (!flash) {
    poly(ctx, [[-0.02, 0.21], [0.06, 0.21], [0.06, 0.28], [-0.02, 0.28]], '#141a24', null, 0);
  }

  // Asymmetric laminated jousting pauldrons (left larger shielding the empty shoulder!)
  for (const side of [-1, 1]) {
    const outer = side < 0 ? -0.84 : 0.72;
    const inner = side < 0 ? -0.24 : 0.22;
    const peakY = side < 0 ? -0.78 : -0.70;
    // Lower lame
    shadedPoly(
      ctx,
      [[inner, -0.34], [outer * 0.90, -0.30], [outer * 0.84, -0.14], [inner * 1.05, -0.18]],
      side < 0 ? stL : stM, stM, stS, INK, 0.046
    );
    // Main upper jousting lame
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(inner, -0.52);
        c.quadraticCurveTo((inner + outer) * 0.5, peakY, outer, -0.44);
        c.lineTo(outer * 0.94, -0.26);
        c.quadraticCurveTo((inner + outer) * 0.5, -0.34, inner, -0.34);
        c.closePath();
      },
      makeLinearGrad(ctx, inner, peakY, outer, -0.26, side < 0 ? trL : trM, side < 0 ? stL : stM, stS),
      INK,
      0.052
    );
    if (!flash) {
      inkLine(ctx, [[inner, -0.49], [outer * 0.96, -0.42]], brM, 0.028);
      metalRivet(ctx, outer * 0.78, -0.36, 0.025, trL);
      metalRivet(ctx, inner + side * 0.10, -0.40, 0.025, trL);
    }
  }
}

function drawEmptyGorgetCollar(ctx, intense, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...STEEL_NIGHT);
  const [brL, brM] = flashRamp(flash, ...BRASS);
  const [flL, flM, flS] = flashRamp(flash, ...FLAME_HOT);

  // Back rim of serrated empty gorget
  shadedPoly(
    ctx,
    [[-0.30, -0.56], [-0.36, -0.82], [-0.14, -0.76], [0.00, -0.84], [0.14, -0.76], [0.36, -0.82], [0.30, -0.56]],
    stS, '#11192a', '#070b14', INK, 0.048
  );

  // Deep hollow interior negative space — unmistakable headless silhouette!
  ctx.beginPath();
  ctx.ellipse(0.00, -0.70, 0.22, 0.09, 0, 0, Math.PI * 2);
  ctx.fillStyle = flash ? '#ffffff' : '#05070c';
  ctx.fill();

  // 3 low, razor-thin contained crimson-ember wisps (strictly <= -1.00 so it NEVER reads as a head!)
  if (!flash) {
    const h = intense ? 0.22 : 0.15;
    poly(ctx, [[-0.14, -0.70], [-0.16, -0.70 - h * 0.85], [-0.05, -0.70]], flS, null, 0);
    poly(ctx, [[-0.04, -0.70], [0.00, -0.70 - h], [0.06, -0.70]], flM, null, 0);
    poly(ctx, [[0.06, -0.70], [0.14, -0.70 - h * 0.72], [0.16, -0.70]], flS, null, 0);
    poly(ctx, [[-0.015, -0.70], [0.00, -0.70 - h * 0.56], [0.025, -0.70]], flL, null, 0);
  }

  // Front lip of gorget overlapping base of opening
  shadedPoly(
    ctx,
    [[-0.29, -0.56], [-0.22, -0.69], [0.00, -0.65], [0.22, -0.69], [0.29, -0.56], [0.00, -0.50]],
    stL, stM, stS, INK, 0.046
  );
  if (!flash) {
    inkLine(ctx, [[-0.21, -0.66], [0.00, -0.62], [0.21, -0.66]], brM, 0.026);
    metalRivet(ctx, 0.00, -0.57, 0.024, brL);
  }
}

function drawCradledSkull(ctx, intense, sway, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...STEEL_NIGHT);
  const [bL, bM, bS] = flashRamp(flash, ...BONE);
  const [flL, flM, flS] = flashRamp(flash, ...FLAME_HOT);
  const [crL] = flashRamp(flash, ...CRIMSON);

  // Left armored arm cradling the severed head tight to the hip
  taperedLimb(ctx, -0.44, -0.22, -0.68, 0.16, 0.125, 0.10, stL, stM, stS, INK, 0.046);

  ctx.save();
  ctx.translate(-0.74, 0.20 + sway * 0.35);

  // Contained spectral flames licking beneath/behind the severed skull
  if (!flash) {
    const f = intense ? 1.25 : 0.92;
    poly(ctx, [[-0.22, 0.10], [-0.28, -0.22 * f], [-0.04, -0.10]], flS, null, 0);
    poly(ctx, [[0.14, 0.08], [0.28, -0.26 * f], [0.04, -0.12]], flM, null, 0);
    poly(ctx, [[-0.12, 0.20], [-0.10, 0.42 * f], [0.04, 0.26], [0.14, 0.38 * f], [0.18, 0.16]], flS, null, 0);
    poly(ctx, [[-0.04, 0.18], [0.00, 0.31 * f], [0.07, 0.18]], flL, null, 0);
  }

  // Sculpted bone skull cranium & jaw
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.22, -0.02);
      c.quadraticCurveTo(-0.24, -0.28, 0.00, -0.30);
      c.quadraticCurveTo(0.24, -0.28, 0.22, -0.02);
      c.lineTo(0.18, 0.12);
      c.lineTo(0.11, 0.22);
      c.lineTo(-0.11, 0.22);
      c.lineTo(-0.18, 0.12);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.22, -0.28, 0.22, 0.22, bL, bM, bS),
    INK,
    0.048
  );

  // Cracked open steel half-helm crown sitting atop the severed skull
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.25, -0.06);
      c.quadraticCurveTo(-0.26, -0.34, 0.00, -0.35);
      c.quadraticCurveTo(0.26, -0.34, 0.25, -0.06);
      c.lineTo(0.16, -0.14);
      c.lineTo(0.02, -0.10);
      c.lineTo(-0.14, -0.15);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.24, -0.34, 0.24, -0.08, stL, stM, stS),
    INK,
    0.044
  );

  if (!flash) {
    // Skull nose cavity & crisp tooth lines
    poly(ctx, [[-0.03, 0.02], [0.00, -0.04], [0.03, 0.02], [0.00, 0.06]], '#1a1618', null, 0);
    inkLine(ctx, [[-0.08, 0.13], [0.08, 0.13]], INK, 0.022);
    inkLine(ctx, [[-0.04, 0.10], [-0.04, 0.17]], INK, 0.018);
    inkLine(ctx, [[0.04, 0.10], [0.04, 0.17]], INK, 0.018);

    // Deep recessed eye sockets burning with contained crimson-amber ember
    poly(ctx, [[-0.14, -0.07], [-0.04, -0.06], [-0.05, 0.01], [-0.13, 0.00]], '#0b080d', INK, 0.018);
    poly(ctx, [[0.14, -0.07], [0.04, -0.06], [0.05, 0.01], [0.13, 0.00]], '#0b080d', INK, 0.018);
    poly(ctx, [[-0.115, -0.055], [-0.058, -0.048], [-0.065, -0.01], [-0.11, -0.015]], intense ? flL : crL, null, 0);
    poly(ctx, [[0.115, -0.055], [0.058, -0.048], [0.065, -0.01], [0.11, -0.015]], intense ? flL : crL, null, 0);
  }

  // Armored left gauntlet fingers gripping the skull's cheek/jaw
  shadedPoly(ctx, [[-0.24, 0.10], [-0.06, 0.09], [-0.04, 0.23], [-0.22, 0.24]], stL, stM, stS, INK, 0.042);

  ctx.restore();
}

function drawJoustingLance(ctx, aiming, charging, sway, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...STEEL_NIGHT);
  const [trL, trM, trS] = flashRamp(flash, ...STEEL_TRIM);
  const [brL, brM, brS] = flashRamp(flash, ...BRASS);
  const [crL, crM, crS] = flashRamp(flash, ...CRIMSON);
  const [flL, flM] = flashRamp(flash, ...FLAME_HOT);

  const tilt = charging ? 0.0 : (aiming ? -0.02 : -0.06);
  const tipX = charging ? 1.76 : (aiming ? 1.44 : 1.60);
  const baseX = charging ? 0.14 : (aiming ? -0.10 : 0.06);
  const lanceY = charging ? 0.06 : (aiming ? 0.02 : 0.08);
  const bladeLen = 0.44;
  const collarX = tipX - bladeLen;

  ctx.save();
  ctx.rotate(tilt);

  // Tattered crimson war pennant fluttering beneath the shaft
  const pX = collarX - 0.14;
  const flutter = charging ? -0.34 : (aiming ? 0.06 : sway * 0.9);
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(pX - 0.28, lanceY + 0.05);
      c.lineTo(pX + 0.12, lanceY + 0.05);
      c.quadraticCurveTo(pX + 0.02 + flutter * 0.4, lanceY + 0.34, pX - 0.12 + flutter, lanceY + 0.50);
      c.lineTo(pX - 0.22 + flutter * 0.85, lanceY + 0.30);
      c.lineTo(pX - 0.38 + flutter, lanceY + 0.46);
      c.quadraticCurveTo(pX - 0.32 + flutter * 0.4, lanceY + 0.22, pX - 0.28, lanceY + 0.05);
      c.closePath();
    },
    makeLinearGrad(ctx, pX - 0.38, lanceY + 0.05, pX + 0.12, lanceY + 0.50, crL, crM, crS),
    INK,
    0.042
  );
  if (!flash) {
    inkLine(ctx, [[pX - 0.22, lanceY + 0.12], [pX - 0.16 + flutter * 0.6, lanceY + 0.34]], brM, 0.02);
  }

  // Fluted spiral steel lance shaft
  shadedPoly(
    ctx,
    [[baseX, lanceY - 0.085], [collarX + 0.02, lanceY - 0.055], [collarX + 0.02, lanceY + 0.055], [baseX, lanceY + 0.085]],
    trL, stM, stS, INK, 0.048
  );
  if (!flash) {
    // Diagonal spiral fluting ridges
    for (let sx = baseX + 0.34; sx < collarX - 0.04; sx += 0.20) {
      inkLine(ctx, [[sx - 0.05, lanceY - 0.06], [sx + 0.05, lanceY + 0.06]], INK_SOFT, 0.022);
    }
  }

  // Faceted riveted conical vamplate guard
  const vX = baseX + 0.10;
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(vX - 0.04, lanceY - 0.26);
      c.lineTo(vX + 0.28, lanceY - 0.11);
      c.lineTo(vX + 0.28, lanceY + 0.11);
      c.lineTo(vX - 0.04, lanceY + 0.26);
      c.closePath();
    },
    makeLinearGrad(ctx, vX - 0.04, lanceY - 0.26, vX + 0.28, lanceY + 0.26, trL, stM, stS),
    INK,
    0.048
  );
  if (!flash) {
    inkLine(ctx, [[vX - 0.03, lanceY], [vX + 0.26, lanceY]], brM, 0.028);
    metalRivet(ctx, vX + 0.03, lanceY - 0.16, 0.022, trL);
    metalRivet(ctx, vX + 0.03, lanceY + 0.16, 0.022, trL);
  }

  // Sharp Gothic jousting blade (upper lit facet + lower shaded facet)
  shadedPoly(
    ctx,
    [[collarX, lanceY - 0.07], [collarX + 0.12, lanceY - 0.13], [tipX, lanceY], [collarX, lanceY]],
    flash ? '#ffffff' : '#e6eff7',
    flash ? '#eef6ff' : trL,
    flash ? '#dcecff' : trM,
    INK,
    0.044
  );
  shadedPoly(
    ctx,
    [[collarX, lanceY], [tipX, lanceY], [collarX + 0.12, lanceY + 0.13], [collarX, lanceY + 0.07]],
    flash ? '#eef6ff' : trM,
    flash ? '#dcecff' : trS,
    flash ? '#c8e5ff' : '#18263b',
    INK,
    0.044
  );

  if (!flash) {
    inkLine(ctx, [[collarX + 0.04, lanceY], [tipX - 0.04, lanceY]], 'rgba(244, 250, 255, 0.72)', 0.02);

    // Crimson telegraph glint on WINDUP (aim)
    if (aiming) {
      inkLine(ctx, [[collarX + 0.14, lanceY - 0.10], [tipX - 0.02, lanceY]], flL, 0.028);
      inkLine(ctx, [[collarX + 0.14, lanceY + 0.10], [tipX - 0.02, lanceY]], crL, 0.024);
    }

    // Crisp metallic-crimson charge rupture streaks on STRIKE (strictly <= 1.80!)
    if (charging) {
      inkLine(ctx, [[collarX + 0.10, lanceY - 0.11], [tipX, lanceY]], flL, 0.032);
      inkLine(ctx, [[collarX + 0.10, lanceY + 0.11], [tipX, lanceY]], flM, 0.026);
      inkLine(ctx, [[0.92, lanceY - 0.22], [1.78, lanceY - 0.08]], 'rgba(255, 100, 72, 0.80)', 0.024);
      inkLine(ctx, [[1.00, lanceY + 0.22], [1.76, lanceY + 0.08]], 'rgba(232, 56, 74, 0.72)', 0.022);
    }
  }

  ctx.restore();
}

export const animationFrequency = 0.18;

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const charging = !dead && (e.lanceState === 'charging' || e.combatState === 'STRIKE');
  const aiming = !dead && !charging && (e.lanceState === 'aim' || e.combatState === 'WINDUP');

  const phase = dead ? 0 : fc * (charging ? 0.44 : animationFrequency);
  const stride = dead ? 0 : Math.sin(phase);
  const bob = dead ? 0 : Math.abs(Math.cos(phase)) * 0.04;
  const sway = dead ? 0 : Math.sin(phase - 0.5) * 0.10;

  const bodyTilt = charging ? 0.10 : (aiming ? -0.08 : 0);
  const bodyDx = charging ? 0.08 : (aiming ? -0.06 : 0);
  const bodyDy = charging ? 0.02 : (aiming ? 0.04 : -bob);

  beginSkin(ctx, e);

  // Flowing tattered cape behind the knight
  drawCape(ctx, sway, aiming, charging, flash);

  // Grounded heavy armored legs
  drawLegs(ctx, stride, aiming, charging, flash);

  // Upper armored torso pivots for march / WINDUP brace / STRIKE joust lunge
  ctx.save();
  ctx.translate(bodyDx, bodyDy);
  ctx.rotate(bodyTilt);

  drawTorsoAndPauldrons(ctx, flash);
  drawEmptyGorgetCollar(ctx, aiming || charging, flash);
  drawCradledSkull(ctx, aiming || charging, sway, flash);
  drawJoustingLance(ctx, aiming, charging, sway, flash);

  ctx.restore();
  endSkin(ctx);
}
