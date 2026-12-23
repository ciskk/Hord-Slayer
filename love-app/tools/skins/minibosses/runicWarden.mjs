/**
 * love-app/tools/skins/minibosses/runicWarden.mjs
 * #34 — Guardião Rúnico (RUNIC_WARDEN) — Miniboss — Lote 7 (6/6 — FINAL)
 * Neo-Arcane / Gothic Ink overhaul ("Sentinela dos Selos Arcanos", facing +X):
 * - Living cathedral bastion: chiseled sapphire-slate cuirass framed in celestial
 *   gold-bronze & night-iron (100% clipped ctx.clip() + INK re-stroke!)
 * - Twin monumental architectural shoulder shield-pillars with gothic arches, inlaid
 *   rune circuit veins & heavy night-iron gauntlets articulating per state
 * - Centerpiece bronze-framed faceted heater-shield crystal core & sentinel crown-helm
 *   with diamond-slit rune eye (replaces legacy flat rectangle!)
 * - Heavy armored bastion greaves with bronze knee-cops in real sentinel march
 * - Upgrades Bestiary HD from STATIC 1 frame -> ANIMATED 4 frames (39/41 -> 40/41!)
 * - 7 distinct combat states (CHASE:0..1, WINDUP:0, STRIKE:0, RECOVERY:0, ENRAGED:0,
 *   ENRAGED_STRIKE:0) with 0 extra atlas slots -> minibosses 124/128!
 *
 * Envelope guardrail: baseRadius=27, MB_CELL=256, prefScale=2.1481, maxHalf=116 px (2.00 R).
 * All pixels across all 7 frames stay strictly inside X ∈ [-1.42, +1.42], Y ∈ [-1.44, +1.20]
 * so scaleFactor=2.1481 locks uniformly.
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

const SLATE_SAPPHIRE = ['#4a82bd', '#224c82', '#0d2242'];
const IRON_NIGHT = ['#56637a', '#262f42', '#101521'];
const BRONZE_CELEST = ['#f2cf7e', '#b88a32', '#573c0e'];
const RUNE_CYAN = ['#e3ffff', '#2eeeff', '#0a7ca6'];
const RUNE_CRIM = ['#ffd6dc', '#ff4757', '#990c22'];
const RECOVERY_DIM = ['#5e697d', '#374052', '#1b202b'];

function drawDiamond(ctx, cx, cy, rx, ry, fill, stroke, lw = 0.028) {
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

function drawShieldPillar(ctx, side, liftY, spreadX, tilt, rec, wind, strike, palettes, flash) {
  const { slL, slM, slS, irL, irM, irS, brL, brM, brS, acL, acM, acD } = palettes;
  ctx.save();
  ctx.translate(side * (0.76 + spreadX), -0.14 + liftY);
  ctx.rotate(side * tilt);

  // Heavy night-iron bastion gauntlet emerging beneath pillar
  shadedPoly(
    ctx,
    [[-0.22, 0.56], [0.22, 0.56], [0.26, 0.80], [0.10, 0.88], [-0.14, 0.86], [-0.26, 0.76]],
    irL, irM, irS, INK, 0.044
  );
  if (!flash) {
    inkLine(ctx, [[-0.20, 0.64], [0.20, 0.64]], brM, 0.032);
    inkLine(ctx, [[-0.08, 0.74], [-0.08, 0.84]], INK_SOFT, 0.024);
    inkLine(ctx, [[0.06, 0.74], [0.06, 0.85]], INK_SOFT, 0.024);
  }

  // Monumental beveled sapphire-slate shield pillar (100% clipped!)
  const tracePillar = (c) => {
    c.moveTo(side * -0.28, -0.58);
    c.lineTo(side * 0.14, -0.82);
    c.lineTo(side * 0.36, -0.34);
    c.lineTo(side * 0.28, 0.58);
    c.lineTo(side * 0.00, 0.68);
    c.lineTo(side * -0.24, 0.54);
    c.closePath();
  };
  pathFillStroke(ctx, tracePillar, makeLinearGrad(ctx, -0.34, -0.82, 0.34, 0.68, slL, slM, slS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    tracePillar(ctx);
    ctx.clip();

    // Inner bevel shadow plane
    poly(ctx, [[side * 0.06, -0.88], [side * 0.44, -0.88], [side * 0.44, 0.74], [side * 0.02, 0.74]], 'rgba(6, 12, 28, 0.46)', null, 0);
    // Sunlit bevel edge
    inkLine(ctx, [[side * -0.24, -0.54], [side * 0.12, -0.76], [side * 0.30, -0.32]], 'rgba(182, 224, 255, 0.36)', 0.036);

    // Carved gothic recessed arch & glowing inlaid rune circuit vein
    poly(ctx, [[side * -0.14, -0.44], [side * 0.06, -0.60], [side * 0.19, -0.30], [side * 0.16, 0.42], [side * -0.12, 0.42]], 'rgba(8, 16, 36, 0.52)', null, 0);
    const veinCol = rec ? acD : (strike ? acL : acM);
    const veinW = rec ? 0.028 : (wind || strike ? 0.052 : 0.038);
    inkLine(ctx, [[side * 0.03, -0.52], [side * 0.03, 0.38]], veinCol, veinW);
    inkLine(ctx, [[side * -0.07, -0.24], [side * 0.12, -0.24]], veinCol, veinW * 0.78);
    inkLine(ctx, [[side * -0.06, 0.14], [side * 0.11, 0.14]], veinCol, veinW * 0.78);
    drawDiamond(ctx, side * 0.03, -0.06, 0.065, 0.088, rec ? acD : acL, INK, 0.022);

    ctx.restore();
  }
  pathFillStroke(ctx, tracePillar, null, INK, 0.052);

  // Celestial bronze crown-cap & rim rivets along pillar top
  if (!flash) {
    inkLine(ctx, [[side * -0.26, -0.56], [side * 0.13, -0.80], [side * 0.33, -0.34]], brL, 0.036);
    shadedPoly(ctx, [[side * -0.24, 0.48], [side * 0.26, 0.50], [side * 0.22, 0.60], [side * -0.20, 0.58]], brL, brM, brS, INK, 0.028);
  }

  // Sharp geometric dome surge bracket on WINDUP / STRIKE (stays strictly inside X <= 1.38!)
  if (!flash && (wind || strike)) {
    ctx.strokeStyle = strike ? acL : acM;
    ctx.lineWidth = strike ? 0.058 : 0.042;
    ctx.beginPath();
    ctx.moveTo(side * 0.38, -0.44);
    ctx.lineTo(side * 0.48, -0.10);
    ctx.lineTo(side * 0.42, 0.38);
    ctx.stroke();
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
  const cast = wind || strike;
  const enraged = !!e.enraged;

  const phase = fc * animationFrequency;
  const stride = (dead || cast || rec) ? 0 : Math.sin(phase);
  const breath = dead ? 0 : (rec ? 0.05 : Math.cos(phase) * 0.045);

  const [slL, slM, slS] = flashRamp(flash, ...SLATE_SAPPHIRE);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_NIGHT);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE_CELEST);
  const rawAcc = rec ? RECOVERY_DIM : (enraged ? RUNE_CRIM : RUNE_CYAN);
  const [acL, acM, acD] = flashRamp(flash, ...rawAcc);
  const palettes = { slL, slM, slS, irL, irM, irS, brL, brM, brS, acL, acM, acD };

  beginSkin(ctx, e);

  // 1. Contained protective rune anchor ring beneath greaves
  if (!flash && !dead && !rec) {
    ctx.save();
    ctx.beginPath();
    ctx.ellipse(0, 1.00, 0.88, 0.14, 0, 0, Math.PI * 2);
    ctx.fillStyle = 'rgba(8, 16, 36, 0.45)';
    ctx.fill();
    ctx.strokeStyle = acD;
    ctx.lineWidth = 0.036;
    ctx.stroke();

    ctx.strokeStyle = acM;
    ctx.lineWidth = 0.026;
    ctx.beginPath();
    ctx.ellipse(0, 1.00, 0.66, 0.10, 0, -0.4 + Math.sin(phase) * 0.3, 2.3 + Math.sin(phase) * 0.3);
    ctx.stroke();

    drawDiamond(ctx, -0.66, 0.96 - breath * 0.8, 0.042, 0.058, acL, acD, 0.018);
    drawDiamond(ctx, 0.68, 0.98 + breath * 0.8, 0.040, 0.054, acM, INK, 0.018);
    ctx.restore();
  }

  // 2. Heavy armored bastion greaves with bronze knee-cops in real sentinel march
  const lLift = Math.max(0, stride) * 0.09;
  const rLift = Math.max(0, -stride) * 0.09;
  const stance = cast ? 0.08 : 0;

  // Left greave
  shadedPoly(ctx, [[-0.58 - stance, 0.34 - lLift], [-0.18 - stance * 0.5, 0.34 - lLift], [-0.16 - stance * 0.5, 0.96 - lLift], [-0.70 - stance, 0.96 - lLift]], irL, irM, irS, INK, 0.048);
  if (!flash) {
    shadedPoly(ctx, [[-0.56 - stance, 0.44 - lLift], [-0.22 - stance * 0.5, 0.44 - lLift], [-0.20 - stance * 0.5, 0.60 - lLift], [-0.58 - stance, 0.60 - lLift]], brL, brM, brS, INK, 0.028);
    inkLine(ctx, [[-0.64 - stance, 0.86 - lLift], [-0.20 - stance * 0.5, 0.86 - lLift]], slL, 0.028);
  }
  // Right greave
  shadedPoly(ctx, [[0.18 + stance * 0.5, 0.34 - rLift], [0.58 + stance, 0.34 - rLift], [0.70 + stance, 0.96 - rLift], [0.16 + stance * 0.5, 0.96 - rLift]], irL, irM, irS, INK, 0.048);
  if (!flash) {
    shadedPoly(ctx, [[0.22 + stance * 0.5, 0.44 - rLift], [0.56 + stance, 0.44 - rLift], [0.58 + stance, 0.60 - rLift], [0.20 + stance * 0.5, 0.60 - rLift]], brL, brM, brS, INK, 0.028);
    inkLine(ctx, [[0.20 + stance * 0.5, 0.86 - rLift], [0.64 + stance, 0.86 - rLift]], slL, 0.028);
  }

  ctx.save();
  ctx.translate(0, breath);

  // 3. Enraged geometric gothic rune crown-arch behind helm (zero blurry glow!)
  if (enraged && !flash && !dead) {
    ctx.save();
    ctx.strokeStyle = acM;
    ctx.lineWidth = 0.046;
    ctx.beginPath();
    ctx.arc(0, -0.78, 0.56, Math.PI * 1.12, Math.PI * 1.88);
    ctx.stroke();
    for (const ang of [-2.4, -2.0, -1.57, -1.14, -0.74]) {
      const r1 = 0.56, r2 = (ang === -1.57) ? 0.66 : 0.64;
      inkLine(ctx, [[Math.cos(ang) * r1, -0.78 + Math.sin(ang) * r1], [Math.cos(ang) * r2, -0.78 + Math.sin(ang) * r2]], acL, 0.036);
    }
    ctx.restore();
  }

  // 4. Sculpted sapphire-slate cuirass + waist fauld + bronze shield reliquary core (100% clipped!)
  const traceCuirass = (c) => {
    c.moveTo(-0.48, -0.64);
    c.lineTo(0.00, -0.80);
    c.lineTo(0.48, -0.64);
    c.lineTo(0.62, 0.14);
    c.lineTo(0.38, 0.68);
    c.lineTo(-0.38, 0.68);
    c.lineTo(-0.62, 0.14);
    c.closePath();
  };
  pathFillStroke(ctx, traceCuirass, makeLinearGrad(ctx, -0.62, -0.80, 0.62, 0.68, slL, slM, slS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceCuirass(ctx);
    ctx.clip();

    // Deep right shadow plane
    poly(ctx, [[0.06, -0.84], [0.68, -0.84], [0.68, 0.74], [0.00, 0.74]], 'rgba(6, 12, 28, 0.44)', null, 0);
    // Sunlit top-left slate facet
    poly(ctx, [[-0.50, -0.64], [0.00, -0.80], [-0.04, -0.44], [-0.56, 0.06]], 'rgba(182, 224, 255, 0.22)', null, 0);
    // Heavy iron armored belt & waist fauld plates
    shadedPoly(ctx, [[-0.64, 0.34], [0.64, 0.34], [0.56, 0.70], [-0.56, 0.70]], irL, irM, irS, INK, 0.036);
    inkLine(ctx, [[-0.58, 0.38], [0.58, 0.38]], brL, 0.038);
    drawDiamond(ctx, 0, 0.50, 0.095, 0.11, brL, INK, 0.026);
    // Subtle carved gothic shoulder rune arcs
    inkLine(ctx, [[-0.42, -0.46], [-0.46, 0.18]], acD, 0.028);
    inkLine(ctx, [[0.42, -0.46], [0.46, 0.18]], acD, 0.028);

    ctx.restore();
  }
  pathFillStroke(ctx, traceCuirass, null, INK, 0.056);

  // Centerpiece celestial-bronze framed heater-shield crystal core
  shadedPoly(ctx, [[-0.36, -0.46], [0.36, -0.46], [0.42, 0.16], [0.00, 0.46], [-0.42, 0.16]], brL, brM, brS, INK, 0.044);
  shadedPoly(ctx, [[-0.27, -0.37], [0.27, -0.37], [0.31, 0.12], [0.00, 0.36], [-0.31, 0.12]], acL, acM, acD, INK, 0.036);
  if (!flash) {
    // Crisp prism facet & inner rune bar
    poly(ctx, [[-0.24, -0.34], [0.00, -0.34], [0.00, 0.32], [-0.28, 0.10]], 'rgba(255, 255, 255, 0.36)', null, 0);
    inkLine(ctx, [[0, -0.22], [0, 0.20]], rec ? '#232834' : '#ffffff', 0.038);
    inkLine(ctx, [[-0.12, -0.06], [0.12, -0.06]], rec ? '#232834' : acL, 0.030);
    // Shield expansion contour during WINDUP / STRIKE
    if (wind || strike) {
      ctx.strokeStyle = strike ? acL : acM;
      ctx.lineWidth = strike ? 0.068 : 0.044;
      ctx.beginPath();
      ctx.moveTo(-0.46, -0.52);
      ctx.lineTo(0.46, -0.52);
      ctx.lineTo(0.52, 0.18);
      ctx.lineTo(0.00, 0.54);
      ctx.lineTo(-0.52, 0.18);
      ctx.closePath();
      ctx.stroke();
    }
  }

  // 5. Twin monumental architectural shield-pillars (real state articulation!)
  const pLift = wind ? -0.18 : (strike ? -0.04 : (rec ? 0.16 : Math.sin(phase) * 0.055));
  const pSpread = wind ? 0.08 : (strike ? -0.04 : (rec ? 0.10 : 0));
  const pTilt = wind ? -0.12 : (strike ? 0.10 : (rec ? 0.18 : Math.sin(phase) * 0.035));
  drawShieldPillar(ctx, -1, pLift, pSpread, pTilt, rec, wind, strike, palettes, flash);
  drawShieldPillar(ctx, 1, pLift, pSpread, pTilt, rec, wind, strike, palettes, flash);

  // 6. Cathedral sentinel crown-helm & glowing diamond-slit rune eye
  const helmDrop = rec ? 0.10 : 0;
  ctx.save();
  ctx.translate(0, helmDrop);

  // Pointed gothic great-helm
  shadedPoly(ctx, [[-0.30, -0.88], [0.00, -1.16], [0.30, -0.88], [0.26, -0.58], [-0.26, -0.58]], irL, irM, irS, INK, 0.050);
  if (!flash) {
    // Celestial bronze crown-crest & central spire
    inkLine(ctx, [[-0.28, -0.88], [0.00, -1.12], [0.28, -0.88]], brL, 0.040);
    inkLine(ctx, [[0, -1.14], [0, -0.94]], brM, 0.036);
    // Dark recessed visor slit
    poly(ctx, [[-0.21, -0.84], [0.21, -0.84], [0.19, -0.71], [-0.19, -0.71]], '#080c14', null, 0);
    // Sharp glowing diamond-slit rune eye
    inkLine(ctx, [[-0.15, -0.775], [0.15, -0.775]], acM, rec ? 0.032 : 0.054);
    drawDiamond(ctx, 0, -0.775, 0.062, 0.068, rec ? acD : acL, INK, 0.022);
  } else {
    drawDiamond(ctx, 0, -0.775, 0.062, 0.068, '#ffffff', INK, 0.022);
  }

  ctx.restore();
  ctx.restore();
  endSkin(ctx);
}

export function drawDying(de, t, R) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, t * 6);
  ctx.rotate(t * 0.16);
  draw({ ...de, radius: R });
  ctx.restore();
}
