/**
 * love-app/tools/skins/enemies/voidScavenger.mjs
 * #36 — Surrupiador do Vazio (VOID_SCAVENGER) — Lote 8: Espectros, Anomalias & Vazio Final (2/7)
 * Neo-Arcane / Gothic Ink overhaul ("Devorador de Almas Errantes", facing +X):
 * - Agile Void-corrupted imp thief: bare shaded jade-emerald hide (100% clipped ctx.clip() + INK!),
 *   diagonal leather sack-harness strap with brass buckle (no vest — unmistakably a goblin!)
 * - Expressive notched goblin ears wearing a stolen gold hoop earring, sharp snout with
 *   greedy fang grin & slanted glowing turquoise-ether eye
 * - Overstuffed patched-leather dimensional loot sack bouncing on back with stitched burlap
 *   patch, glowing torn cyan seam, gold coins & overflowing faceted cyan XP soul-gems
 * - Digitigrade scampering legs & articulated bone claws (active WINDUP:0 lunge with both
 *   claws spread & cyan ether sparks!)
 *
 * Envelope guardrail: baseRadius=12, MOB_CELL=160, prefScale=2.8, maxHalf=72 px (2.1428 R).
 * All pixels across all 7 frames (CHASE:0..5, WINDUP:0) stay strictly inside
 * X ∈ [-1.42, +1.50], Y ∈ [-1.24, +1.10] so scaleFactor=2.8 locks uniformly.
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

export const animationFrequency = 0.28;

const IMP_JADE = ['#3cd19c', '#188563', '#093d30'];
const SACK_LEATHER = ['#945d39', '#5e361c', '#2b1609'];
const PATCH_BURLAP = ['#b89b6e', '#80643e', '#47341e'];
const LOOT_GOLD = ['#ffe478', '#d49a24', '#6e4708'];
const XP_TURQ = ['#e3ffff', '#2bf5ec', '#0b8a91'];
const CLAW_BONE = ['#ece6d8', '#bfb7a4', '#70695b'];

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

function drawLegs(ctx, stride, lunging, flash) {
  const [ijL, ijM, ijS] = flashRamp(flash, ...IMP_JADE);
  const [cbL, cbM, cbS] = flashRamp(flash, ...CLAW_BONE);

  const drawOneLeg = (hipX, dir, lift) => {
    const kneeX = hipX + (lunging ? 0.14 : dir * 0.18);
    const kneeY = 0.56 - lift * 0.5;
    const footX = hipX + (lunging ? -0.18 : dir * 0.34);
    const footY = 0.88 - lift;
    inkLine(ctx, [[hipX, 0.32], [kneeX, kneeY], [footX, footY]], INK, 0.17);
    inkLine(ctx, [[hipX, 0.32], [kneeX, kneeY], [footX, footY]], dir > 0 ? ijM : ijS, 0.095);
    if (!flash && dir > 0) {
      inkLine(ctx, [[hipX, 0.32], [kneeX, kneeY]], ijL, 0.032);
    }
    // Clawed goblin foot
    shadedPoly(
      ctx,
      [[footX - 0.10, footY - 0.04], [footX + 0.14, footY - 0.02], [footX + 0.18, footY + 0.06], [footX - 0.11, footY + 0.06]],
      cbL, cbM, cbS, INK, 0.030
    );
  };

  const bLift = lunging ? 0.08 : Math.max(0, -stride) * 0.10;
  const fLift = lunging ? 0.14 : Math.max(0, stride) * 0.10;
  drawOneLeg(-0.08, -stride, bLift);
  drawOneLeg(0.20, stride, fLift);
}

function drawLootSack(ctx, bagSway, lunging, flash) {
  const [skL, skM, skS] = flashRamp(flash, ...SACK_LEATHER);
  const [pbL, pbM, pbS] = flashRamp(flash, ...PATCH_BURLAP);
  const [gdL, gdM, gdS] = flashRamp(flash, ...LOOT_GOLD);
  const [xpL, xpM, xpD] = flashRamp(flash, ...XP_TURQ);

  ctx.save();
  ctx.translate(-0.56, -0.10);
  ctx.rotate(bagSway);

  // Overflowing treasure bursting out of the cinched sack mouth!
  if (!flash) {
    // Stolen gold coins peeking left & right
    ctx.beginPath();
    ctx.arc(-0.20, -0.48, 0.085, 0, Math.PI * 2);
    ctx.fillStyle = gdM;
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.030;
    ctx.stroke();

    ctx.beginPath();
    ctx.arc(0.14, -0.50, 0.075, 0, Math.PI * 2);
    ctx.fillStyle = gdL;
    ctx.fill();
    ctx.stroke();

    // Faceted cyan XP soul-gems overflowing from mouth
    drawDiamond(ctx, -0.04, -0.60, 0.13, 0.19, makeLinearGrad(ctx, -0.17, -0.79, 0.09, -0.41, xpL, xpM, xpD), INK, 0.032);
    poly(ctx, [[-0.04, -0.76], [-0.04, -0.44], [-0.14, -0.60]], 'rgba(255,255,255,0.44)', null, 0);
    drawDiamond(ctx, -0.22, -0.58, 0.072, 0.11, xpM, INK, 0.024);
  }

  // Heavy patched leather loot sack body (100% clipped!)
  const traceSack = (c) => {
    c.moveTo(-0.20, -0.36);
    c.lineTo(0.16, -0.34);
    c.quadraticCurveTo(0.46, -0.14, 0.44, 0.24);
    c.quadraticCurveTo(0.32, 0.50, -0.08, 0.48);
    c.quadraticCurveTo(-0.52, 0.44, -0.58, 0.06);
    c.quadraticCurveTo(-0.54, -0.28, -0.20, -0.36);
    c.closePath();
  };
  pathFillStroke(ctx, traceSack, makeLinearGrad(ctx, -0.58, -0.36, 0.44, 0.48, skL, skM, skS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceSack(ctx);
    ctx.clip();

    // Bottom-right shadow fold
    poly(ctx, [[0.04, -0.40], [0.54, -0.40], [0.54, 0.56], [-0.26, 0.56], [-0.02, 0.22]], 'rgba(24, 10, 4, 0.46)', null, 0);
    // Leather wrinkle crease
    inkLine(ctx, [[-0.36, -0.18], [-0.22, 0.18]], INK_SOFT, 0.028);

    // Stitched burlap patch on left cheek of sack
    shadedPoly(ctx, [[-0.48, -0.02], [-0.22, -0.10], [-0.18, 0.18], [-0.44, 0.24]], pbL, pbM, pbS, INK, 0.028);
    inkLine(ctx, [[-0.46, -0.04], [-0.42, 0.02]], '#2b1609', 0.018);
    inkLine(ctx, [[-0.24, -0.12], [-0.20, -0.06]], '#2b1609', 0.018);

    // Glowing torn dimensional seam showing bright cyan XP treasure inside
    drawDiamond(ctx, 0.04, 0.02, lunging ? 0.16 : 0.14, 0.20, makeLinearGrad(ctx, -0.10, -0.18, 0.18, 0.22, xpL, xpM, xpD), INK, 0.030);
    poly(ctx, [[0.04, -0.14], [0.04, 0.18], [-0.06, 0.02]], 'rgba(255,255,255,0.42)', null, 0);

    ctx.restore();
  }
  pathFillStroke(ctx, traceSack, null, INK, 0.050);

  // Cinched ruffle collar & gold rope tie around neck of sack
  shadedPoly(ctx, [[-0.26, -0.48], [0.22, -0.46], [0.16, -0.32], [-0.20, -0.34]], skL, skM, skS, INK, 0.038);
  inkLine(ctx, [[-0.22, -0.34], [0.18, -0.32]], gdL, 0.048);
  inkLine(ctx, [[-0.22, -0.34], [0.18, -0.32]], '#6e4708', 0.014);

  ctx.restore();
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const lunging = !dead && e.combatState === 'WINDUP';

  const phase = fc * animationFrequency;
  const stride = dead ? 0 : (lunging ? 0.65 : Math.sin(phase));
  const lift = dead ? 0 : Math.abs(Math.cos(phase));
  const bob = dead ? 0 : (lunging ? -0.08 : -lift * 0.075);
  const bagSway = dead ? 0 : (lunging ? -0.16 : Math.sin(phase - 0.6) * 0.11);

  const [ijL, ijM, ijS] = flashRamp(flash, ...IMP_JADE);
  const [slL, slM, slS] = flashRamp(flash, ...SACK_LEATHER);
  const [gdL, gdM, gdS] = flashRamp(flash, ...LOOT_GOLD);
  const [xpL, xpM, xpD] = flashRamp(flash, ...XP_TURQ);
  const [cbL, cbM, cbS] = flashRamp(flash, ...CLAW_BONE);

  beginSkin(ctx, e);

  // 1. Digitigrade scampering legs
  drawLegs(ctx, stride, lunging, flash);

  ctx.save();
  ctx.translate(0, bob);

  // 2. Back reaching arm (only extended prominently on WINDUP:0 lunge!)
  if (lunging) {
    inkLine(ctx, [[0.34, -0.16], [0.78, -0.26], [1.08, -0.44]], INK, 0.165);
    inkLine(ctx, [[0.34, -0.16], [0.78, -0.26], [1.08, -0.44]], ijS, 0.088);
    shadedPoly(ctx, [[1.04, -0.46], [1.34, -0.60], [1.22, -0.36]], cbL, cbM, cbS, INK, 0.028);
    shadedPoly(ctx, [[1.06, -0.38], [1.36, -0.42], [1.18, -0.24]], cbL, cbM, cbS, INK, 0.028);
  }

  // 3. Overstuffed dimensional loot sack bouncing on back
  drawLootSack(ctx, bagSway, lunging, flash);

  // 4. Hunched bare jade goblin torso & diagonal leather sack-harness strap (100% clipped!)
  const traceTorso = (c) => {
    c.moveTo(-0.22, -0.34);
    c.lineTo(0.38, -0.30);
    c.lineTo(0.50, 0.22);
    c.lineTo(0.24, 0.50);
    c.lineTo(-0.26, 0.36);
    c.closePath();
  };
  pathFillStroke(ctx, traceTorso, makeLinearGrad(ctx, -0.26, -0.34, 0.50, 0.50, ijL, ijM, ijS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceTorso(ctx);
    ctx.clip();

    // Anatomical bare jade back/side shadow plane & sunlit chest highlight
    poly(ctx, [[-0.30, -0.38], [0.06, -0.34], [0.08, 0.54], [-0.30, 0.54]], 'rgba(6, 36, 28, 0.44)', null, 0);
    poly(ctx, [[0.14, -0.28], [0.46, -0.24], [0.50, 0.14], [0.22, 0.12]], 'rgba(130, 245, 200, 0.22)', null, 0);
    // Subtle goblin rib & spine creases
    inkLine(ctx, [[-0.12, -0.02], [0.02, 0.38]], INK_SOFT, 0.024);
    inkLine(ctx, [[0.18, 0.14], [0.36, 0.10]], 'rgba(9, 61, 48, 0.55)', 0.022);
    inkLine(ctx, [[0.16, 0.26], [0.34, 0.22]], 'rgba(9, 61, 48, 0.55)', 0.022);
    // Diagonal leather sack-harness strap & brass buckle
    shadedPoly(ctx, [[-0.24, -0.30], [-0.08, -0.36], [0.44, 0.22], [0.28, 0.32]], slL, slM, slS, INK, 0.030);
    shadedPoly(ctx, [[0.06, -0.06], [0.18, -0.10], [0.22, 0.02], [0.10, 0.06]], gdL, gdM, gdS, INK, 0.022);

    ctx.restore();
  }
  pathFillStroke(ctx, traceTorso, null, INK, 0.048);

  // 5. Sneaky goblin head, notched ears + stolen gold earring & greedy fang grin
  ctx.save();
  ctx.translate(lunging ? 0.08 : 0.02, lunging ? 0.04 : 0);
  if (lunging) ctx.rotate(0.10);

  // Sweeping back notched ear + stolen gold hoop earring!
  shadedPoly(ctx, [[0.06, -0.58], [-0.28, -1.08], [0.24, -0.78]], ijM, ijS, '#05261e', INK, 0.044);
  if (!flash) {
    ctx.beginPath();
    ctx.arc(-0.08, -0.86, 0.068, 0, Math.PI * 2);
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.044;
    ctx.stroke();
    ctx.strokeStyle = gdL;
    ctx.lineWidth = 0.024;
    ctx.stroke();
  }

  // Head & pointed snout with greedy fang grin
  const traceHead = (c) => {
    c.moveTo(0.02, -0.32);
    c.lineTo(0.04, -0.64);
    c.lineTo(0.42, -0.78);
    c.lineTo(0.68, -0.58);
    c.lineTo(0.98, -0.36);
    c.lineTo(0.62, -0.26);
    c.lineTo(lunging ? 0.78 : 0.54, lunging ? -0.10 : -0.18);
    c.lineTo(0.32, -0.14);
    c.closePath();
  };
  pathFillStroke(ctx, traceHead, makeLinearGrad(ctx, 0.02, -0.78, 0.98, -0.14, ijL, ijM, ijS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceHead(ctx);
    ctx.clip();
    // Dark lower cheek shadow
    poly(ctx, [[0.00, -0.34], [0.98, -0.34], [0.98, -0.06], [0.00, -0.06]], 'rgba(6, 36, 28, 0.36)', null, 0);
    // Greedy jagged fang grin mouth slit
    if (lunging) {
      poly(ctx, [[0.44, -0.29], [0.76, -0.28], [0.70, -0.12], [0.40, -0.16]], '#0c0812', null, 0);
      poly(ctx, [[0.52, -0.28], [0.58, -0.19], [0.64, -0.28]], cbL, null, 0);
      poly(ctx, [[0.64, -0.14], [0.68, -0.22], [0.72, -0.14]], cbL, null, 0);
    } else {
      inkLine(ctx, [[0.38, -0.26], [0.66, -0.30]], '#0b0812', 0.044);
      poly(ctx, [[0.48, -0.27], [0.54, -0.20], [0.58, -0.28]], cbL, null, 0);
    }
    ctx.restore();
  }
  pathFillStroke(ctx, traceHead, null, INK, 0.046);

  // Near pointed ear fin
  shadedPoly(ctx, [[0.20, -0.74], [0.32, -1.04], [0.44, -0.66]], ijL, ijM, ijS, INK, 0.036);

  // Slanted glowing turquoise-ether eye & mischievous brow ridge
  poly(ctx, [[0.30, -0.58], [0.58, -0.52], [0.46, -0.40]], flash ? '#ffffff' : xpM, INK, 0.034);
  if (!flash) {
    ctx.beginPath();
    ctx.arc(0.46, -0.49, 0.032, 0, Math.PI * 2);
    ctx.fillStyle = xpL;
    ctx.fill();
    inkLine(ctx, [[0.28, -0.61], [0.60, -0.55]], INK, 0.040);
  }
  ctx.restore();

  // 6. Front reaching agile imp arm & splayed curved bone claws
  const elX = lunging ? 0.78 : (0.64 + stride * 0.14);
  const elY = lunging ? 0.14 : 0.24;
  const hX = lunging ? 1.08 : (0.92 + stride * 0.10);
  const hY = lunging ? -0.02 : 0.08;
  inkLine(ctx, [[0.28, 0.06], [elX, elY], [hX, hY]], INK, 0.18);
  inkLine(ctx, [[0.28, 0.06], [elX, elY], [hX, hY]], ijM, 0.10);
  if (!flash) {
    inkLine(ctx, [[0.30, 0.04], [elX, elY - 0.02]], ijL, 0.030);
    // Leather wrist wrap
    poly(ctx, [[hX - 0.10, hY - 0.07], [hX - 0.01, hY - 0.07], [hX - 0.01, hY + 0.07], [hX - 0.10, hY + 0.07]], slM, INK, 0.024);
  }

  // Curved splayed bone claws (open greedy snatch!)
  shadedPoly(ctx, [[hX - 0.02, hY - 0.08], [hX + 0.30, hY - 0.22], [hX + 0.16, hY + 0.02]], cbL, cbM, cbS, INK, 0.030);
  shadedPoly(ctx, [[hX + 0.02, hY + 0.02], [hX + 0.34, hY - 0.02], [hX + 0.14, hY + 0.18]], cbL, cbM, cbS, INK, 0.030);

  // Crisp cyan ether snatch sparks on WINDUP:0 (strictly inside X <= 1.48!)
  if (lunging && !flash) {
    drawDiamond(ctx, 1.40, -0.24, 0.048, 0.068, xpL, xpD, 0.018);
    drawDiamond(ctx, 1.44, 0.08, 0.042, 0.058, xpM, INK, 0.018);
  }

  ctx.restore();
  endSkin(ctx);
}

export function drawDying(de, t, R) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, t * 4);
  ctx.rotate(t * 0.3);
  draw({ ...de, radius: R });
  ctx.restore();
}
