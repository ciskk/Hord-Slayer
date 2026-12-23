/**
 * love-app/tools/skins/enemies/runeScribe.mjs
 * #31 — Escriba das Runas (RUNE_SCRIBE) — Lote 7: Culto Sombrio & Runas Arcanas (3/6)
 * Neo-Arcane / Gothic Ink overhaul ("Litógrafo do Escudo Espectral", facing +X):
 * - Faithful to the "escribas cegos" lore: aged-parchment gothic cowl with criss-crossed
 *   ritual linen blindfold, fluttering ribbon tail & glowing faceted diamond-cyan astral rune
 * - Layered plum-indigo archivist vestments (100% clipped ctx.clip() + INK re-stroke!) with
 *   dark shoulder mantle, bronze collar brooch & inscribed central parchment stole
 * - Subtle crisp diamond levitation motes beneath floating hem (reinforces "Flutuante")
 * - Sculpted pale scholar hands: rear supporting hand cradling an open bronze-bound leather
 *   grimoire with animated turning page leaf & faceted cyan diamond barrier shield sigil;
 *   front weaving hand tracing glyphs (CHASE) or raised casting containment brackets (WINDUP)
 * - Active WINDUP:0 pose (driven by combatState === 'WINDUP' or rangedCastTimer > 0)
 *
 * Envelope guardrail: baseRadius=15, MOB_CELL=160, prefScale=2.5333, maxHalf=72 px (1.8947 R).
 * All pixels across all 7 frames (CHASE:0..5, WINDUP:0) stay strictly inside
 * X ∈ [-1.10, +1.50], Y ∈ [-1.32, +1.18] so scaleFactor=2.5333 locks uniformly.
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

export const animationFrequency = 0.16;

const VEST_PLUM = ['#7a3c82', '#4c1f57', '#210a29'];
const MANTLE_DEEP = ['#5c2868', '#33123d', '#15061c'];
const PARCHMENT = ['#edd79e', '#c9a962', '#7d6232'];
const LINEN_WRAP = ['#f0e8d5', '#c7bca6', '#756a58'];
const TOMB_LEATHER = ['#422a4d', '#24142e', '#110817'];
const BRONZE_CLASP = ['#e0b052', '#9c6e1e', '#4d3209'];
const ASTRAL_CYAN = ['#e3fcff', '#4ce8ff', '#1089b8'];
const SKIN_PALE = ['#dcd7cc', '#aba498', '#686259'];

function drawDiamond(ctx, cx, cy, rx, ry, fill, stroke, lw = 0.032) {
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

function drawGrimoire(ctx, x, y, tilt, turnPhase, casting, flash) {
  const [tlL, tlM, tlS] = flashRamp(flash, ...TOMB_LEATHER);
  const [bcL, bcM, bcS] = flashRamp(flash, ...BRONZE_CLASP);
  const [pgL, pgM, pgS] = flashRamp(flash, ...PARCHMENT);
  const [lnL, lnM] = flashRamp(flash, ...LINEN_WRAP);
  const [cyL, cyM, cyD] = flashRamp(flash, ...ASTRAL_CYAN);

  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(tilt);

  // Open heavy dark-leather cover backing
  shadedPoly(
    ctx,
    [[-0.46, -0.34], [0.00, -0.22], [0.46, -0.34], [0.50, 0.28], [0.00, 0.42], [-0.50, 0.28]],
    tlL, tlM, tlS, INK, 0.048
  );

  // Bronze corner clasps & spine caps
  if (!flash) {
    shadedPoly(ctx, [[-0.46, -0.34], [-0.34, -0.31], [-0.35, -0.21], [-0.47, -0.23]], bcL, bcM, bcS, INK, 0.024);
    shadedPoly(ctx, [[0.34, -0.31], [0.46, -0.34], [0.47, -0.23], [0.35, -0.21]], bcL, bcM, bcS, INK, 0.024);
    shadedPoly(ctx, [[-0.50, 0.18], [-0.37, 0.21], [-0.37, 0.31], [-0.50, 0.28]], bcL, bcM, bcS, INK, 0.024);
    shadedPoly(ctx, [[0.37, 0.21], [0.50, 0.18], [0.50, 0.28], [0.37, 0.31]], bcL, bcM, bcS, INK, 0.024);
    poly(ctx, [[-0.045, -0.22], [0.045, -0.22], [0.045, 0.40], [-0.045, 0.40]], bcM, INK, 0.026);
  }

  // Stacked aged-parchment left & right pages
  shadedPoly(
    ctx,
    [[-0.40, -0.25], [0.00, -0.15], [0.00, 0.33], [-0.41, 0.22]],
    lnL, pgL, pgM, INK, 0.036
  );
  shadedPoly(
    ctx,
    [[0.00, -0.15], [0.40, -0.25], [0.41, 0.22], [0.00, 0.33]],
    pgL, pgM, pgS, INK, 0.036
  );

  // Fine calligraphic runic lines on left page
  if (!flash) {
    const lineCol = casting ? cyD : '#5a3d28';
    inkLine(ctx, [[-0.33, -0.12], [-0.10, -0.06]], lineCol, 0.028);
    inkLine(ctx, [[-0.34, -0.02], [-0.09, 0.04]], lineCol, 0.026);
    inkLine(ctx, [[-0.34, 0.08], [-0.16, 0.13]], lineCol, 0.026);
    inkLine(ctx, [[-0.12, 0.13], [-0.07, 0.14]], cyM, 0.028);
    inkLine(ctx, [[-0.32, 0.17], [-0.14, 0.22]], '#6b482e', 0.022);
    // Faint rune dot glyphs on right page under sigil
    inkLine(ctx, [[0.08, -0.10], [0.32, -0.16]], 'rgba(16, 137, 184, 0.48)', 0.022);
    inkLine(ctx, [[0.08, 0.21], [0.33, 0.14]], 'rgba(16, 137, 184, 0.48)', 0.022);
  }

  // Spine crease
  inkLine(ctx, [[0.00, -0.15], [0.00, 0.33]], INK, 0.042);

  // Animated curling/turning parchment leaf driven by phase
  if (!flash) {
    const curl = Math.sin(turnPhase);
    const tipX = curl * 0.20;
    const tipLift = Math.abs(Math.cos(turnPhase)) * 0.08 + 0.05;
    shadedPoly(
      ctx,
      [[0.00, -0.14], [tipX, -0.22 - tipLift], [tipX * 0.92, 0.22 - tipLift * 0.6], [0.00, 0.30]],
      '#fff8e6', lnM, pgM, INK_SOFT, 0.024
    );
  }

  // Sharp faceted diamond-cyan containment barrier sigil hovering over right page
  const sigX = 0.21;
  const sigY = casting ? -0.02 : 0.01;
  const sigR = casting ? 0.19 : 0.155;
  if (!flash) {
    // Crisp angled outer containment seal
    drawDiamond(ctx, sigX, sigY, sigR * 1.12, sigR * 1.38, null, cyD, 0.036);
    // Main faceted shield diamond
    drawDiamond(ctx, sigX, sigY, sigR * 0.88, sigR * 1.12, makeLinearGrad(ctx, sigX - sigR, sigY - sigR, sigX + sigR, sigY + sigR, cyL, cyM, cyD), INK, 0.034);
    // Inner top-left light facet & dark core cross
    poly(ctx, [[sigX, sigY - sigR * 1.00], [sigX, sigY + sigR * 1.00], [sigX - sigR * 0.72, sigY]], 'rgba(255, 255, 255, 0.42)', null, 0);
    drawDiamond(ctx, sigX, sigY, sigR * 0.30, sigR * 0.38, cyL, cyD, 0.022);
    if (casting) {
      inkLine(ctx, [[sigX - sigR * 1.24, sigY], [sigX - sigR * 0.98, sigY]], cyL, 0.028);
      inkLine(ctx, [[sigX + sigR * 0.98, sigY], [sigX + sigR * 1.24, sigY]], cyL, 0.028);
    }
  } else {
    drawDiamond(ctx, sigX, sigY, sigR * 0.92, sigR * 1.16, '#ffffff', INK, 0.032);
  }

  ctx.restore();
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const casting = !dead && (e.combatState === 'WINDUP' || (e.rangedCastTimer || 0) > 0);

  const phase = fc * animationFrequency;
  const hover = dead ? 0 : (casting ? -0.10 : Math.sin(phase) * 0.08);
  const sway = dead ? 0 : Math.sin(phase + 0.8);
  const bookBob = dead ? 0 : Math.cos(phase) * 0.045;

  const [vpL, vpM, vpS] = flashRamp(flash, ...VEST_PLUM);
  const [mnL, mnM, mnS] = flashRamp(flash, ...MANTLE_DEEP);
  const [pgL, pgM, pgS] = flashRamp(flash, ...PARCHMENT);
  const [lnL, lnM, lnS] = flashRamp(flash, ...LINEN_WRAP);
  const [bcL, bcM, bcS] = flashRamp(flash, ...BRONZE_CLASP);
  const [cyL, cyM, cyD] = flashRamp(flash, ...ASTRAL_CYAN);
  const [skL, skM, skS] = flashRamp(flash, ...SKIN_PALE);

  beginSkin(ctx, e);

  // 1. Subtle crisp diamond levitation motes beneath floating hem (reinforces "Flutuante")
  if (!flash && !dead) {
    const mShift = Math.sin(phase * 1.3) * 0.05;
    drawDiamond(ctx, -0.44, 0.98 + mShift, 0.045, 0.068, cyM, INK, 0.022);
    drawDiamond(ctx, -0.10, 1.04 - mShift * 0.8, 0.055, 0.082, cyL, cyD, 0.022);
    drawDiamond(ctx, 0.16, 0.97 + mShift * 0.6, 0.038, 0.056, cyM, INK, 0.020);
  }

  ctx.save();
  ctx.translate(0, hover);

  // 2. Fluttering ritual linen blindfold ribbon tail behind hood
  const tailY = -0.58 + sway * 0.08;
  shadedPoly(
    ctx,
    [[-0.50, -0.68], [-0.84, tailY], [-0.79, tailY + 0.11], [-0.48, -0.56]],
    lnL, lnM, lnS, INK, 0.038
  );

  // 3. Layered plum-indigo archivist cloak + inscribed parchment stole (100% clipped!)
  const traceCloak = (c) => {
    c.moveTo(-0.56, -0.38);
    c.lineTo(0.22, -0.38);
    c.lineTo(0.32, 0.24);
    c.lineTo(0.28 - sway * 0.04, 0.82);
    c.lineTo(0.06, 0.66);
    c.lineTo(-0.08 + sway * 0.05, 0.94);
    c.lineTo(-0.28, 0.70);
    c.lineTo(-0.46 - sway * 0.04, 0.88);
    c.lineTo(-0.56, 0.66);
    c.lineTo(-0.74 + sway * 0.05, 0.84);
    c.lineTo(-0.64, 0.16);
    c.closePath();
  };
  pathFillStroke(ctx, traceCloak, makeLinearGrad(ctx, -0.74, -0.38, 0.32, 0.94, vpL, vpM, vpS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceCloak(ctx);
    ctx.clip();

    // Right deep shadow plane
    poly(ctx, [[-0.02, -0.42], [0.38, -0.42], [0.38, 0.98], [-0.08, 0.98]], 'rgba(12, 5, 22, 0.48)', null, 0);
    // Vertical drapery creases
    inkLine(ctx, [[-0.48, -0.18], [-0.58, 0.78]], INK_SOFT, 0.032);
    inkLine(ctx, [[0.14, -0.14], [0.18, 0.76]], 'rgba(10, 4, 18, 0.55)', 0.032);

    // Central aged-parchment liturgical stole edged in bronze with runic glyphs
    shadedPoly(ctx, [[-0.32, -0.38], [-0.02, -0.38], [-0.04, 0.78], [-0.36, 0.74]], pgL, pgM, pgS, INK, 0.036);
    inkLine(ctx, [[-0.34, 0.67], [-0.05, 0.70]], bcM, 0.032);
    // Inscribed gold/cyan runes along stole
    drawDiamond(ctx, -0.18, -0.10, 0.048, 0.068, cyM, bcS, 0.022);
    inkLine(ctx, [[-0.18, 0.05], [-0.18, 0.28]], '#6e4f23', 0.026);
    inkLine(ctx, [[-0.24, 0.14], [-0.12, 0.14]], '#6e4f23', 0.024);
    drawDiamond(ctx, -0.19, 0.40, 0.042, 0.058, bcL, '#5a3c12', 0.020);
    inkLine(ctx, [[-0.20, 0.52], [-0.20, 0.60]], '#6e4f23', 0.024);

    // Dark scalloped shoulder mantle capelet
    shadedPoly(ctx, [[-0.58, -0.38], [0.24, -0.38], [0.28, -0.12], [0.06, -0.02], [-0.16, -0.14], [-0.38, -0.02], [-0.64, -0.14]], mnL, mnM, mnS, INK, 0.038);
    inkLine(ctx, [[-0.58, -0.15], [-0.38, -0.06], [-0.16, -0.17], [0.06, -0.06], [0.24, -0.14]], bcM, 0.024);

    ctx.restore();
  }
  pathFillStroke(ctx, traceCloak, null, INK, 0.052);

  // Bronze collar clasp brooch anchoring mantle
  if (!flash) {
    drawDiamond(ctx, -0.14, -0.34, 0.085, 0.10, bcL, INK, 0.032);
    drawDiamond(ctx, -0.14, -0.34, 0.038, 0.048, cyL, cyD, 0.018);
  }

  // 4. Sculpted aged-parchment gothic cowl & blindfolded astral seer face
  const traceHood = (c) => {
    c.moveTo(-0.56, -0.38);
    c.lineTo(-0.46, -0.94);
    c.quadraticCurveTo(-0.14, -1.24, 0.16, -0.98);
    c.lineTo(0.28, -0.56);
    c.lineTo(0.18, -0.34);
    c.lineTo(-0.44, -0.34);
    c.closePath();
  };
  pathFillStroke(ctx, traceHood, makeLinearGrad(ctx, -0.56, -1.16, 0.28, -0.34, pgL, pgM, pgS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceHood(ctx);
    ctx.clip();
    // Sunlit top-left fold highlight & right cowl shadow
    poly(ctx, [[0.00, -1.22], [0.34, -1.22], [0.34, -0.30], [-0.04, -0.30]], 'rgba(58, 38, 16, 0.34)', null, 0);
    inkLine(ctx, [[-0.42, -0.88], [-0.14, -1.08], [0.10, -0.94]], 'rgba(255, 246, 214, 0.55)', 0.036);
    inkLine(ctx, [[-0.48, -0.44], [0.22, -0.44]], bcM, 0.026);
    ctx.restore();
  }
  pathFillStroke(ctx, traceHood, null, INK, 0.052);

  if (!flash) {
    // Deep recessed hood shadow cavity
    poly(ctx, [[-0.22, -0.84], [0.06, -0.88], [0.22, -0.66], [0.16, -0.38], [-0.16, -0.38], [-0.28, -0.60]], '#0b0712', null, 0);
    // Subtle pale lower jaw / chin emerging under the blindfold
    shadedPoly(ctx, [[-0.10, -0.54], [0.14, -0.54], [0.12, -0.40], [-0.08, -0.40]], skL, skM, skS, INK, 0.028);
    // Criss-crossed ritual linen blindfold (faithful to "escribas cegos"!)
    shadedPoly(ctx, [[-0.26, -0.70], [0.21, -0.72], [0.21, -0.54], [-0.25, -0.52]], lnL, lnM, lnS, INK, 0.034);
    inkLine(ctx, [[-0.24, -0.63], [0.20, -0.60]], INK_SOFT, 0.020);
    inkLine(ctx, [[-0.22, -0.57], [0.18, -0.67]], 'rgba(117, 106, 88, 0.55)', 0.016);
    // Contained glowing diamond-cyan astral rune centered on blindfold
    drawDiamond(ctx, 0.02, -0.63, casting ? 0.072 : 0.058, casting ? 0.092 : 0.074, cyL, cyD, 0.024);
    if (casting) {
      inkLine(ctx, [[-0.10, -0.63], [-0.06, -0.63]], cyM, 0.024);
      inkLine(ctx, [[0.10, -0.63], [0.14, -0.63]], cyM, 0.024);
    }
  } else {
    drawDiamond(ctx, 0.02, -0.63, 0.062, 0.080, '#ffffff', INK, 0.028);
  }

  // 5. Rear supporting sleeve & pale scholar hand cradling the open grimoire
  const bookX = casting ? 0.54 : 0.42;
  const bookY = (casting ? 0.02 : 0.14) + bookBob;
  const bookTilt = dead ? dead * 0.3 : (casting ? -0.10 : 0.04);

  shadedPoly(
    ctx,
    [[-0.08, -0.12], [0.06, -0.10], [0.24, 0.24], [0.14, 0.36], [-0.04, 0.14]],
    vpL, vpM, vpS, INK, 0.042
  );
  if (!flash) {
    inkLine(ctx, [[0.12, 0.32], [0.24, 0.22]], bcM, 0.028);
  }
  shadedPoly(
    ctx,
    [[0.16, 0.26], [0.34, 0.22], [0.36, 0.36], [0.18, 0.40]],
    skL, skM, skS, INK, 0.034
  );

  // 6. Open bronze-bound astral grimoire with animated turning page & diamond barrier sigil
  drawGrimoire(ctx, bookX, bookY, bookTilt, phase * 1.15, casting, flash);

  // 7. Front weaving sleeve & conjuring hand (traces page in CHASE, raised casting in WINDUP)
  if (casting) {
    shadedPoly(
      ctx,
      [[-0.26, -0.14], [-0.10, -0.22], [0.20, -0.32], [0.24, -0.18], [-0.08, -0.02]],
      vpL, vpM, vpS, INK, 0.042
    );
    if (!flash) inkLine(ctx, [[0.18, -0.32], [0.23, -0.18]], bcL, 0.028);
    // Raised casting palm with splayed astral fingers
    shadedPoly(
      ctx,
      [[0.22, -0.30], [0.40, -0.36], [0.46, -0.24], [0.34, -0.16], [0.22, -0.18]],
      skL, skM, skS, INK, 0.032
    );
    if (!flash) {
      // Crisp geometric containment brackets & 3 diamond rune sparks ahead of grimoire (X <= 1.44!)
      ctx.strokeStyle = cyM;
      ctx.lineWidth = 0.046;
      ctx.beginPath();
      ctx.moveTo(1.10, -0.26);
      ctx.lineTo(1.22, -0.12);
      ctx.lineTo(1.22, 0.14);
      ctx.lineTo(1.10, 0.28);
      ctx.stroke();

      ctx.strokeStyle = cyL;
      ctx.lineWidth = 0.028;
      ctx.beginPath();
      ctx.moveTo(1.24, -0.18);
      ctx.lineTo(1.34, -0.06);
      ctx.lineTo(1.34, 0.08);
      ctx.lineTo(1.24, 0.20);
      ctx.stroke();

      drawDiamond(ctx, 1.38, -0.28, 0.052, 0.070, cyL, cyD, 0.020);
      drawDiamond(ctx, 1.44, 0.01, 0.048, 0.064, cyL, cyD, 0.020);
      drawDiamond(ctx, 1.36, 0.30, 0.048, 0.064, cyM, INK, 0.020);
    }
  } else {
    // Calm scholar sleeve poised above left page of the open grimoire
    const handNudge = Math.sin(phase) * 0.03;
    shadedPoly(
      ctx,
      [[-0.28, -0.10], [-0.14, -0.18], [0.12, -0.04 + handNudge], [0.06, 0.10 + handNudge], [-0.18, 0.04]],
      vpL, vpM, vpS, INK, 0.042
    );
    if (!flash) inkLine(ctx, [[0.10, -0.04 + handNudge], [0.06, 0.10 + handNudge]], bcM, 0.028);
    shadedPoly(
      ctx,
      [[0.08, -0.02 + handNudge], [0.24, 0.00 + handNudge], [0.26, 0.10 + handNudge], [0.10, 0.12 + handNudge]],
      skL, skM, skS, INK, 0.032
    );
  }

  ctx.restore();
  endSkin(ctx);
}

export function drawDying(de, t, R) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, -t * 3);
  ctx.scale(1 - t * 0.18, 1 + t * 0.10);
  draw({ ...de, radius: R });
  ctx.restore();
}
