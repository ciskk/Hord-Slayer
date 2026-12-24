/**
 * love-app/tools/skins/enemies/mirrorBanshee.mjs
 * #35 — Banshee dos Espelhos (MIRROR_BANSHEE) — Lote 8: Espectros, Anomalias & Vazio Final (1/7)
 * Neo-Arcane / Gothic Ink overhaul ("O Eco dos Lamentos Decaídos", facing +X):
 * - Aristocratic drowned court lady: billowing mourning veil, layered amethyst-mist gown
 *   (100% clipped ctx.clip() + INK re-stroke!) dissolving into sinuous floating tails,
 *   dark corset bodice & antique-silver lace collar
 * - Fractured 3-point antique-silver court tiara with central ice-crystal drop & melancholic
 *   pale spectral visage with sharp glowing ice-cyan eyes & gothic wailing mouth
 *   (replaces the legacy Halloween ghost square eyes/mouth!)
 * - Draped spectral sleeve & sculpted pale hand gripping an ornate pointed gothic
 *   silver hand mirror with faceted enchanted mirror-water glass, arcane crack & shards
 * - Active WINDUP:0 pose (driven by combatState === 'WINDUP' or rangedCastTimer > 0)
 *
 * Envelope guardrail: baseRadius=13, MOB_CELL=160, prefScale=2.8, maxHalf=72 px (1.978 R).
 * All pixels across all 7 frames (CHASE:0..5, WINDUP:0) stay strictly inside
 * X ∈ [-1.18, +1.54], Y ∈ [-1.36, +1.24] so scaleFactor=2.8 locks uniformly.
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

const VEIL_VIOLET = ['#a582f0', '#633ba8', '#291254'];
const GOWN_MIST = ['#d6c7ff', '#9c7ee0', '#4f2c8f'];
const SILVER_ANTIQUE = ['#dce3f0', '#8d99b3', '#383f54'];
const SKIN_PALE = ['#f4f2fc', '#cfcbe0', '#847ea3'];
const MIRROR_GLASS = ['#ebffff', '#7beeff', '#2b95c4'];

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

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const wailing = !dead && (e.combatState === 'WINDUP' || (e.rangedCastTimer || 0) > 0);

  const phase = fc * animationFrequency;
  const hover = dead ? 0 : (wailing ? -0.09 : Math.sin(phase) * 0.08);
  const wave = dead ? 0 : Math.sin(phase + 0.6) * 0.11;
  const drift = dead ? 0 : Math.cos(phase + 0.4) * 0.06;

  const [vvL, vvM, vvS] = flashRamp(flash, ...VEIL_VIOLET);
  const [gmL, gmM, gmS] = flashRamp(flash, ...GOWN_MIST);
  const [svL, svM, svS] = flashRamp(flash, ...SILVER_ANTIQUE);
  const [skL, skM, skS] = flashRamp(flash, ...SKIN_PALE);
  const [mgL, mgM, mgD] = flashRamp(flash, ...MIRROR_GLASS);

  beginSkin(ctx, e);
  if (!flash) {
    ctx.globalAlpha *= e.isDecoy ? 0.42 : 0.94;
  }

  ctx.save();
  ctx.translate(0, hover);

  // 1. Floating faceted mirror shards drifting around silhouette
  if (!flash && !dead) {
    drawDiamond(ctx, -0.78, -0.18 + drift, 0.055, 0.10, mgL, INK, 0.022);
    drawDiamond(ctx, -0.62, 0.56 - drift, 0.045, 0.082, mgM, INK, 0.020);
    drawDiamond(ctx, 0.34, -0.82 - drift * 0.8, 0.046, 0.085, mgL, mgD, 0.020);
  }

  // 2. Flowing mourning veil & layered aristocratic court gown (100% clipped!)
  const traceVeil = (c) => {
    c.moveTo(-0.38, -0.78);
    c.quadraticCurveTo(-0.08, -1.06, 0.24, -0.82);
    c.quadraticCurveTo(0.36, -0.44, 0.40, 0.06);
    c.quadraticCurveTo(0.46 + wave * 0.3, 0.48, 0.32 + wave * 0.6, 0.92);
    c.quadraticCurveTo(0.18, 0.58, 0.04 + wave * 0.5, 1.06);
    c.quadraticCurveTo(-0.12, 0.66, -0.26 - wave * 0.4, 0.96);
    c.quadraticCurveTo(-0.42, 0.60, -0.58 + wave * 0.5, 0.84);
    c.quadraticCurveTo(-0.62, 0.38, -0.72, 0.30);
    c.quadraticCurveTo(-0.56, -0.20, -0.38, -0.78);
    c.closePath();
  };
  pathFillStroke(ctx, traceVeil, makeLinearGrad(ctx, -0.72, -1.00, 0.46, 1.06, vvL, vvM, vvS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceVeil(ctx);
    ctx.clip();

    // Deep rear/right shadow fold
    poly(ctx, [[0.08, -1.06], [0.54, -1.06], [0.54, 1.12], [0.00, 1.12]], 'rgba(18, 6, 38, 0.46)', null, 0);

    // Inner ethereal misty-lavender court gown
    const traceGown = (c) => {
      c.moveTo(-0.22, -0.34);
      c.lineTo(0.22, -0.34);
      c.quadraticCurveTo(0.34, 0.24, 0.28 + wave * 0.4, 0.88);
      c.lineTo(0.06 + wave * 0.5, 0.64);
      c.lineTo(-0.10 - wave * 0.3, 0.98);
      c.lineTo(-0.34, 0.62);
      c.quadraticCurveTo(-0.38, 0.14, -0.22, -0.34);
      c.closePath();
    };
    pathFillStroke(ctx, traceGown, makeLinearGrad(ctx, -0.34, -0.34, 0.34, 0.98, gmL, gmM, gmS), INK_SOFT, 0.030);

    // Dark velvet corset bodice & silver lace collar trim
    shadedPoly(ctx, [[-0.22, -0.34], [0.22, -0.34], [0.16, 0.08], [0.00, 0.20], [-0.16, 0.08]], vvS, '#230e47', '#110626', INK, 0.030);
    inkLine(ctx, [[-0.24, -0.32], [0.00, -0.22], [0.24, -0.32]], svL, 0.034);
    inkLine(ctx, [[0.00, -0.22], [0.00, 0.16]], svM, 0.024);
    drawDiamond(ctx, 0.00, -0.22, 0.045, 0.056, mgL, svS, 0.018);

    // Delicate trailing highlight wisps
    inkLine(ctx, [[-0.46, -0.40], [-0.52, 0.48]], 'rgba(218, 198, 255, 0.30)', 0.030);
    inkLine(ctx, [[0.14, 0.22], [0.20 + wave * 0.3, 0.72]], 'rgba(235, 255, 255, 0.28)', 0.024);

    ctx.restore();
  }
  pathFillStroke(ctx, traceVeil, null, INK, 0.050);

  // 3. Fractured 3-point antique-silver court tiara with ice-crystal drop
  shadedPoly(
    ctx,
    [[-0.22, -0.82], [-0.26, -1.04], [-0.12, -0.92], [0.02, -1.18], [0.14, -0.92], [0.28, -1.00], [0.24, -0.80]],
    svL, svM, svS, INK, 0.036
  );
  if (!flash) {
    drawDiamond(ctx, 0.02, -0.96, 0.046, 0.068, mgL, mgD, 0.018);
  }

  // 4. Recessed veil framing melancholic pale court visage (no ghost squares!)
  if (!flash) {
    poly(ctx, [[-0.22, -0.82], [0.02, -0.90], [0.24, -0.80], [0.24, -0.42], [0.02, -0.26], [-0.18, -0.42]], '#120824', null, 0);
  }
  shadedPoly(ctx, [[-0.14, -0.78], [0.02, -0.85], [0.20, -0.74], [0.21, -0.48], [0.04, -0.32], [-0.13, -0.48]], skL, skM, skS, INK, 0.036);
  if (!flash) {
    // Swept spectral hair bangs framing temple
    shadedPoly(ctx, [[-0.16, -0.78], [0.02, -0.86], [0.06, -0.74], [-0.12, -0.64]], vvM, vvS, '#1a0a36', INK, 0.024);
    // Melancholic eye hollows & glowing ice-cyan eyes
    const eyeCol = wailing ? mgL : mgM;
    inkLine(ctx, [[-0.08, -0.63], [0.01, -0.60]], '#1b102e', 0.056);
    inkLine(ctx, [[0.08, -0.60], [0.18, -0.63]], '#1b102e', 0.056);
    inkLine(ctx, [[-0.07, -0.625], [0.00, -0.60]], eyeCol, wailing ? 0.044 : 0.034);
    inkLine(ctx, [[0.09, -0.60], [0.17, -0.625]], eyeCol, wailing ? 0.044 : 0.034);
    // Tear-streak silver glint
    inkLine(ctx, [[-0.03, -0.56], [-0.04, -0.46]], 'rgba(123, 238, 255, 0.55)', 0.018);
    // Gothic wailing mouth (subtle solemn sigh in CHASE, resonant wail in WINDUP)
    if (wailing) {
      poly(ctx, [[0.01, -0.48], [0.11, -0.48], [0.13, -0.36], [0.06, -0.31], [-0.01, -0.36]], '#0c051a', eyeCol, 0.024);
    } else {
      inkLine(ctx, [[0.02, -0.42], [0.09, -0.43]], '#180c2c', 0.030);
    }
  }

  // 5. Mirror coordinates & ornate antique-silver hand mirror
  const mx = wailing ? 0.86 : 0.78;
  const my = wailing ? -0.18 : -0.06;
  const mRot = dead ? (0.15 + dead * 0.65) : (wailing ? 0.03 : (0.15 + Math.sin(phase) * 0.05));

  // Draped spectral sleeve extending naturally from shoulder to mirror handle
  shadedPoly(
    ctx,
    [[0.16, -0.18], [0.30, -0.22], [mx - 0.04, my + 0.24], [mx - 0.14, my + 0.36], [0.18, 0.06]],
    gmL, gmM, gmS, INK, 0.040
  );
  if (!flash) {
    inkLine(ctx, [[mx - 0.08, my + 0.22], [mx - 0.16, my + 0.34]], svL, 0.028);
  }

  ctx.save();
  ctx.translate(mx, my + (dead ? dead * 0.18 : 0));
  ctx.rotate(mRot);

  // Fluted antique-silver mirror handle
  shadedPoly(ctx, [[-0.06, 0.26], [0.06, 0.26], [0.045, 0.60], [-0.045, 0.60]], svL, svM, svS, INK, 0.038);
  drawDiamond(ctx, 0, 0.60, 0.068, 0.068, svL, INK, 0.028);

  // Ornate pointed gothic antique-silver mirror frame
  const traceFrame = (c) => {
    c.moveTo(0, -0.66);
    c.lineTo(0.28, -0.36);
    c.lineTo(0.32, 0.02);
    c.lineTo(0, 0.34);
    c.lineTo(-0.32, 0.02);
    c.lineTo(-0.28, -0.36);
    c.closePath();
  };
  pathFillStroke(ctx, traceFrame, makeLinearGrad(ctx, -0.32, -0.66, 0.32, 0.34, svL, svM, svS), INK, 0.046);
  if (!flash) {
    // Top finial spire & filigree side cusps
    drawDiamond(ctx, 0, -0.70, 0.055, 0.09, svL, INK, 0.024);
    inkLine(ctx, [[-0.31, -0.18], [-0.37, -0.18]], svL, 0.032);
    inkLine(ctx, [[0.31, -0.18], [0.37, -0.18]], svL, 0.032);
  }

  // Faceted enchanted mirror-water glass surface
  const traceGlass = (c) => {
    c.moveTo(0, -0.50);
    c.lineTo(0.19, -0.30);
    c.lineTo(0.22, -0.02);
    c.lineTo(0, 0.20);
    c.lineTo(-0.22, -0.02);
    c.lineTo(-0.19, -0.30);
    c.closePath();
  };
  pathFillStroke(
    ctx,
    traceGlass,
    wailing ? mgL : makeLinearGrad(ctx, -0.22, -0.50, 0.22, 0.20, mgL, mgM, mgD),
    INK,
    0.036
  );

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceGlass(ctx);
    ctx.clip();
    // Deep water shadow + crisp diagonal crystal sheen
    poly(ctx, [[-0.02, -0.54], [0.28, -0.54], [0.28, 0.24], [-0.14, 0.24]], 'rgba(20, 74, 122, 0.32)', null, 0);
    poly(ctx, [[-0.22, -0.10], [0.16, -0.48], [0.22, -0.38], [-0.16, 0.02]], 'rgba(255, 255, 255, 0.56)', null, 0);
    // Fine arcane fracture crack across enchanted mirror
    inkLine(ctx, [[0.06, -0.44], [-0.03, -0.20], [0.06, -0.04], [-0.04, 0.14]], wailing ? '#ffffff' : '#184e78', 0.024);
    ctx.restore();

    if (wailing) {
      // Crisp prism star-glint & twin forward shard-chevrons on WINDUP:0 (X <= 1.50!)
      inkLine(ctx, [[-0.14, -0.16], [0.14, -0.16]], '#ffffff', 0.034);
      inkLine(ctx, [[0, -0.34], [0, 0.02]], '#ffffff', 0.034);
      ctx.strokeStyle = mgL;
      ctx.lineWidth = 0.044;
      ctx.beginPath();
      ctx.moveTo(0.40, -0.36);
      ctx.lineTo(0.54, -0.16);
      ctx.lineTo(0.40, 0.04);
      ctx.stroke();
    }
  }

  ctx.restore();

  // Sculpted pale slender hand wrapping physically over mirror handle
  shadedPoly(
    ctx,
    [[mx - 0.12, my + 0.26], [mx + 0.06, my + 0.28], [mx + 0.07, my + 0.42], [mx - 0.11, my + 0.42]],
    skL, skM, skS, INK, 0.032
  );
  if (!flash) {
    inkLine(ctx, [[mx - 0.06, my + 0.32], [mx + 0.06, my + 0.33]], INK_SOFT, 0.018);
    inkLine(ctx, [[mx - 0.06, my + 0.37], [mx + 0.06, my + 0.38]], INK_SOFT, 0.018);
  }

  ctx.restore();
  endSkin(ctx);
}

export function drawDying(de, t, R) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, -t * 4);
  ctx.scale(1 - t * 0.16, 1 + t * 0.12);
  draw({ ...de, radius: R });
  ctx.restore();
}
