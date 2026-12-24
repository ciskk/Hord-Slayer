/**
 * love-app/tools/skins/enemies/cursedChest.mjs
 * #37 — Baú Mímico (CURSED_CHEST) — Lote 8: Espectros, Anomalias & Vazio Final (3/7 — último mob comum!)
 * Neo-Arcane / Gothic Ink overhaul ("A Ilusão da Cobiça Mortífera", facing +X):
 * - Imperial oak, forged riveted iron & aged-brass treasure chest (100% clipped ctx.clip() + INK!)
 *   with plank seams, woodgrain, corner armor caps, riveted brass straps & gothic lockplate
 * - SLEEP:0 disguise stays unmistakably a treasure chest, adding a subtle dark lid-seam crack
 *   with a faint suspicious violet-amber glint (tactical Bestiary tell!)
 * - Awake mimic (CHASE:0..5, WINDUP:0): 4 articulated iron-clawed scurrying legs, deep
 *   crimson-abyssal throat with twin fierce glowing amber eyes peering from the shadow,
 *   irregular jagged bone fangs with dark gums & a thick muscular S-curved prehensile tongue
 * - Active WINDUP:0 jaw snap rearing wider open with cursed-violet glint sparks!
 *
 * Envelope guardrail: baseRadius=18, MOB_CELL=160, prefScale=2.1111, maxHalf=72 px (1.8947 R).
 * All pixels across all 8 frames (CHASE:0..5, WINDUP:0, SLEEP:0) stay strictly inside
 * X ∈ [-1.42, +1.54], Y ∈ [-1.28, +1.22] so scaleFactor=2.1111 locks uniformly.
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

export const animationFrequency = 0.25;

const OAK_DARK = ['#9e6032', '#66381a', '#2e1609'];
const BRASS_AGED = ['#f2ca63', '#bd8c24', '#5c3f09'];
const IRON_RIVET = ['#657085', '#343b4a', '#141821'];
const MAW_CRIMSON = ['#6b1433', '#36071b', '#14020b'];
const TONGUE_FLESH = ['#f57ad4', '#bd2d8f', '#610c48'];
const EYE_GLOW = ['#fff2a6', '#ffbd2e', '#d65a00'];
const CURSE_VIOLET = ['#f2c2ff', '#d452ff', '#7214a8'];
const FANG_BONE = ['#f5f0e1', '#cfc6b0', '#7a7262'];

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

function drawRivets(ctx, pts, col) {
  for (const [rx, ry] of pts) {
    ctx.beginPath();
    ctx.arc(rx, ry, 0.032, 0, Math.PI * 2);
    ctx.fillStyle = col;
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.016;
    ctx.stroke();
  }
}

function drawMimicLegs(ctx, scurry, windup, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON_RIVET);
  const [okM, okS] = flashRamp(flash, OAK_DARK[1], OAK_DARK[2]);
  const [fbL, fbM, fbS] = flashRamp(flash, ...FANG_BONE);

  const drawLeg = (side, hipX, hipY, step, front) => {
    const kX = hipX + side * (windup ? 0.30 : 0.24);
    const kY = hipY + (windup ? 0.14 : 0.06) + step * 0.06;
    const fX = hipX + side * (windup ? 0.48 : 0.42) + step * 0.10;
    const fY = hipY + (front ? 0.56 : 0.48) - Math.abs(step) * 0.06;

    inkLine(ctx, [[hipX, hipY], [kX, kY], [fX, fY]], INK, 0.19);
    inkLine(ctx, [[hipX, hipY], [kX, kY], [fX, fY]], front ? irM : okS, 0.105);
    if (!flash && front) {
      inkLine(ctx, [[hipX, hipY], [kX, kY]], irL, 0.032);
    }
    // Curved iron-bone claw tip
    shadedPoly(
      ctx,
      [[fX - side * 0.06, fY - 0.04], [fX + side * 0.18, fY + 0.02], [fX + side * 0.06, fY + 0.10]],
      front ? fbL : irM, front ? fbM : irS, fbS, INK, 0.026
    );
  };

  // Rear pair (drawn darker/slightly higher behind chest)
  drawLeg(-1, -0.58, 0.42, -scurry, false);
  drawLeg(1, 0.58, 0.42, scurry, false);
  // Front pair
  drawLeg(-1, -0.62, 0.50, scurry, true);
  drawLeg(1, 0.62, 0.50, -scurry, true);
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const awake = !!e.isAwakeMimic;
  const windup = awake && !dead && e.combatState === 'WINDUP';

  const phase = fc * animationFrequency;
  const bite = dead ? dead * 0.12 : (windup ? -0.16 : Math.sin(phase) * 0.085);
  const scurry = dead ? 0 : (windup ? 0.5 : Math.sin(phase * 1.15));
  const rearY = windup ? -0.06 : 0;

  const [okL, okM, okS] = flashRamp(flash, ...OAK_DARK);
  const [brL, brM, brS] = flashRamp(flash, ...BRASS_AGED);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_RIVET);
  const [mwL, mwM, mwS] = flashRamp(flash, ...MAW_CRIMSON);
  const [tgL, tgM, tgS] = flashRamp(flash, ...TONGUE_FLESH);
  const [eyL, eyM, eyD] = flashRamp(flash, ...EYE_GLOW);
  const [cvL, cvM, cvD] = flashRamp(flash, ...CURSE_VIOLET);
  const [fbL, fbM, fbS] = flashRamp(flash, ...FANG_BONE);

  beginSkin(ctx, e);

  // 1. 4 Articulated iron-clawed mimic legs (only when awake!)
  if (awake) {
    drawMimicLegs(ctx, scurry, windup, flash);
  }

  ctx.save();
  ctx.translate(0, rearY);

  // 2. Abyssal throat cavity, twin predatory amber eyes & sinuous tongue (when awake)
  if (awake) {
    // Deep crimson-black throat backing
    const traceMaw = (c) => {
      c.moveTo(-0.70, -0.18);
      c.lineTo(0.68, -0.44 + bite);
      c.lineTo(0.76, 0.24);
      c.lineTo(-0.70, 0.24);
      c.closePath();
    };
    pathFillStroke(ctx, traceMaw, makeLinearGrad(ctx, -0.70, -0.44, 0.76, 0.24, mwS, mwM, mwL), INK, 0.044);

    if (!flash) {
      // Twin fierce glowing predatory amber eyes peering from shadowed upper throat!
      const eyeY = -0.16 + bite * 0.4;
      const eH = windup ? 0.088 : 0.068;
      shadedPoly(ctx, [[-0.28, eyeY - eH * 0.4], [-0.04, eyeY + eH * 0.5], [-0.24, eyeY + eH]], eyL, eyM, eyD, INK, 0.022);
      shadedPoly(ctx, [[0.14, eyeY + eH * 0.5], [0.40, eyeY - eH * 0.4], [0.34, eyeY + eH]], eyL, eyM, eyD, INK, 0.022);
      ctx.beginPath();
      ctx.arc(-0.16, eyeY + eH * 0.25, 0.024, 0, Math.PI * 2);
      ctx.arc(0.26, eyeY + eH * 0.25, 0.024, 0, Math.PI * 2);
      ctx.fillStyle = '#18050a';
      ctx.fill();
    }

    // Thick muscular S-curved prehensile tongue whipping out right side (X <= 1.44!)
    const lash = windup ? 0.14 : Math.sin(phase * 1.4) * 0.06;
    const traceTongue = (c) => {
      c.moveTo(0.16, 0.08);
      c.quadraticCurveTo(0.58, -0.02 + lash, 0.94, 0.16 + lash);
      c.quadraticCurveTo(1.20, 0.30 + lash, 1.38 + (windup ? 0.06 : 0), 0.18 + lash * 0.4);
      c.quadraticCurveTo(1.22, 0.44 + lash, 0.90, 0.36 + lash);
      c.quadraticCurveTo(0.54, 0.22 + lash * 0.5, 0.18, 0.24);
      c.closePath();
    };
    pathFillStroke(ctx, traceTongue, makeLinearGrad(ctx, 0.16, 0.0, 1.38, 0.42, tgL, tgM, tgS), INK, 0.042);
    if (!flash) {
      inkLine(ctx, [[0.32, 0.14], [0.76, 0.18 + lash], [1.14, 0.28 + lash]], 'rgba(97, 12, 72, 0.65)', 0.026);
      inkLine(ctx, [[0.42, 0.06], [0.80, 0.10 + lash]], 'rgba(255, 224, 248, 0.60)', 0.022);
      if (windup) {
        drawDiamond(ctx, 1.42, 0.04, 0.042, 0.058, cvL, cvD, 0.016);
      }
    }
  }

  // 3. Lower imperial oak, riveted iron & aged-brass chest body (100% clipped!)
  const lowTop = awake ? 0.16 : -0.04;
  const traceBase = (c) => {
    c.moveTo(-0.78, lowTop);
    c.lineTo(0.78, lowTop);
    c.lineTo(0.76, 0.68);
    c.lineTo(-0.76, 0.68);
    c.closePath();
  };
  pathFillStroke(ctx, traceBase, makeLinearGrad(ctx, -0.78, lowTop, 0.78, 0.68, okL, okM, okS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceBase(ctx);
    ctx.clip();

    // Bottom shadow & oak plank horizontal seams
    poly(ctx, [[-0.84, 0.46], [0.84, 0.46], [0.84, 0.74], [-0.84, 0.74]], 'rgba(28, 12, 4, 0.46)', null, 0);
    inkLine(ctx, [[-0.78, (lowTop + 0.68) * 0.5], [0.78, (lowTop + 0.68) * 0.5]], '#2b1407', 0.032);
    // Subtle ink woodgrain curves
    inkLine(ctx, [[-0.30, lowTop + 0.12], [0.22, lowTop + 0.16]], 'rgba(46, 22, 9, 0.45)', 0.022);
    inkLine(ctx, [[-0.22, 0.52], [0.34, 0.56]], 'rgba(46, 22, 9, 0.45)', 0.022);

    // Forged-iron corner armor caps
    poly(ctx, [[-0.82, lowTop], [-0.64, lowTop], [-0.64, 0.72], [-0.82, 0.72]], irM, INK, 0.028);
    poly(ctx, [[0.64, lowTop], [0.82, lowTop], [0.82, 0.72], [0.64, 0.72]], irM, INK, 0.028);

    // Riveted aged-brass vertical binding straps
    for (const side of [-1, 1]) {
      const sx1 = side * 0.36;
      const sx2 = side * 0.58;
      const xL = Math.min(sx1, sx2);
      const xW = Math.abs(sx2 - sx1);
      ctx.fillStyle = makeLinearGrad(ctx, xL, lowTop, xL + xW, 0.68, brL, brM, brS);
      ctx.fillRect(xL, lowTop, xW, 0.68 - lowTop);
      ctx.strokeStyle = INK;
      ctx.lineWidth = 0.030;
      ctx.strokeRect(xL, lowTop, xW, 0.68 - lowTop);
      drawRivets(ctx, [[xL + xW * 0.5, lowTop + 0.12], [xL + xW * 0.5, 0.56]], brL);
    }

    ctx.restore();
  }
  pathFillStroke(ctx, traceBase, null, INK, 0.052);

  // Dark gums + 5 irregular jagged lower bone fangs (when awake!)
  if (awake) {
    if (!flash) {
      poly(ctx, [[-0.72, 0.14], [0.72, 0.14], [0.70, 0.24], [-0.70, 0.24]], mwM, INK, 0.026);
    }
    const fangs = [
      [-0.62, 0.20, 0.20, 0.36],
      [-0.38, 0.20, 0.18, 0.22],
      [-0.14, 0.20, 0.22, 0.28],
      [0.14, 0.20, 0.18, 0.24],
      [0.42, 0.20, 0.22, 0.38],
    ];
    for (const [fx, fy, fw, fh] of fangs) {
      shadedPoly(ctx, [[fx, fy], [fx + fw * 0.52, fy - fh], [fx + fw, fy]], fbL, fbM, fbS, INK, 0.032);
    }
  }

  // 4. Hinged barrel-vaulted upper chest lid jaw (tight Y guardrail!)
  ctx.save();
  ctx.translate(-0.78, awake ? -0.04 : -0.04);
  ctx.rotate(awake ? (windup ? -0.48 : (-0.30 + bite)) : 0);

  const traceLid = (c) => {
    c.moveTo(0, 0);
    c.lineTo(0, -0.28);
    c.lineTo(0.18, -0.48);
    c.lineTo(1.38, -0.48);
    c.lineTo(1.56, -0.28);
    c.lineTo(1.56, 0);
    c.closePath();
  };
  pathFillStroke(ctx, traceLid, makeLinearGrad(ctx, 0, -0.48, 1.56, 0, okL, okM, okS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceLid(ctx);
    ctx.clip();

    // Curved top highlight plank & lower brow shadow
    poly(ctx, [[0, -0.52], [1.60, -0.52], [1.60, -0.32], [0, -0.32]], 'rgba(255, 214, 168, 0.20)', null, 0);
    inkLine(ctx, [[0, -0.24], [1.56, -0.24]], '#2b1407', 0.032);
    inkLine(ctx, [[0.38, -0.38], [1.06, -0.36]], 'rgba(46, 22, 9, 0.45)', 0.022);

    // Forged-iron lid corner caps
    poly(ctx, [[0, -0.52], [0.16, -0.52], [0.16, 0.04], [0, 0.04]], irM, INK, 0.028);
    poly(ctx, [[1.40, -0.52], [1.58, -0.52], [1.58, 0.04], [1.40, 0.04]], irM, INK, 0.028);

    // Riveted aged-brass lid straps
    for (const lx of [0.20, 1.18]) {
      ctx.fillStyle = makeLinearGrad(ctx, lx, -0.48, lx + 0.22, 0, brL, brM, brS);
      ctx.fillRect(lx, -0.50, 0.22, 0.52);
      ctx.strokeStyle = INK;
      ctx.lineWidth = 0.030;
      ctx.strokeRect(lx, -0.50, 0.22, 0.52);
      drawRivets(ctx, [[lx + 0.11, -0.36], [lx + 0.11, -0.10]], brL);
    }

    ctx.restore();
  }
  pathFillStroke(ctx, traceLid, null, INK, 0.052);

  if (awake) {
    // 5 irregular jagged upper bone fangs hanging from lid
    const uFangs = [
      [0.14, 0.0, 0.20, 0.34],
      [0.40, 0.0, 0.18, 0.22],
      [0.64, 0.0, 0.22, 0.30],
      [0.92, 0.0, 0.18, 0.24],
      [1.18, 0.0, 0.22, 0.38],
    ];
    for (const [fx, fy, fw, fh] of uFangs) {
      shadedPoly(ctx, [[fx, fy], [fx + fw * 0.48, fy + fh], [fx + fw, fy]], fbL, fbM, fbS, INK, 0.032);
    }
    if (!flash && windup) {
      drawDiamond(ctx, 1.62, -0.18, 0.055, 0.075, cvL, cvD, 0.018);
    }
  } else {
    // SLEEP:0 ornate gothic brass lockplate + dark keyhole & suspicious seam glint!
    if (!flash) {
      inkLine(ctx, [[0.04, 0.0], [1.52, 0.0]], cvM, 0.032);
    }
    shadedPoly(
      ctx,
      [[0.62, -0.16], [0.94, -0.16], [0.98, 0.08], [0.78, 0.26], [0.58, 0.08]],
      brL, brM, brS, INK, 0.038
    );
    if (!flash) {
      ctx.beginPath();
      ctx.arc(0.78, -0.02, 0.048, 0, Math.PI * 2);
      ctx.fillStyle = '#12081a';
      ctx.fill();
      poly(ctx, [[0.75, 0.00], [0.81, 0.00], [0.83, 0.14], [0.73, 0.14]], '#12081a', null, 0);
      // Faint suspicious cursed glint peeking inside keyhole
      ctx.beginPath();
      ctx.arc(0.78, -0.02, 0.020, 0, Math.PI * 2);
      ctx.fillStyle = cvL;
      ctx.fill();
    }
  }

  ctx.restore();
  ctx.restore();
  endSkin(ctx);
}

export function drawDying(de, t, R) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, t * 5);
  ctx.rotate(t * 0.20);
  draw({ ...de, radius: R, isAwakeMimic: true });
  ctx.restore();
}
