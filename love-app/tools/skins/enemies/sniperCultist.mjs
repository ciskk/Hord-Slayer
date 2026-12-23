/**
 * love-app/tools/skins/enemies/sniperCultist.mjs
 * #32 — Arqueiro de Éter (SNIPER_CULTIST) — Lote 7: Culto Sombrio & Runas Arcanas (4/6)
 * Neo-Arcane / Gothic Ink overhaul ("Olho da Seita Cega", facing +X):
 * - Faithful to the "arqueiros cerimoniais que arrancaram os próprios olhos" lore:
 *   pointed hunter hood framing a forged dark-iron ceremonial mask with sealed eye scars
 *   and a glowing vertical third-eye ether diamond sigil (flares white-violet near full draw!)
 * - Asymmetrical twilight-amethyst hunter cloak (100% clipped ctx.clip() + INK re-stroke!)
 *   with dark shoulder shawl, diagonal leather baldric, back quiver with violet-fletched
 *   ether arrows & stealth boots in real walking/braced stance
 * - Carved pale-bone & obsidian-steel recurve longbow with dynamic tensioned ether string,
 *   sculpted bow arm + drawing hand & faceted crystal ether arrow
 * - Splits into BODY:0..5 for true 360° live bow/string/arrow/laser alignment in hordeRenderer.lua
 *
 * Envelope guardrail: baseRadius=14, MOB_CELL=160, prefScale=2.7143, maxHalf=72 px (1.8947 R).
 * All pixels across all 13 frames (CHASE:0..5, WINDUP:0, BODY:0..5) stay strictly inside
 * X ∈ [-1.18, +1.64], Y ∈ [-1.36, +1.18] so scaleFactor=2.7143 locks uniformly.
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

const HUNTER_CLOAK = ['#683496', '#3d1961', '#1a092b'];
const SHAWL_OBS = ['#3e2a54', '#221433', '#0e0717'];
const LEATHER_DARK = ['#4d3845', '#2b1e29', '#140c14'];
const MASK_IRON = ['#7a8296', '#424757', '#1a1d26'];
const BOW_BONE = ['#ece6d5', '#c4baa3', '#7a7262'];
const BOW_STEEL = ['#6b7385', '#343a47', '#151821'];
const ETHER_GLOW = ['#fff2ff', '#e066ff', '#8f24cc'];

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

function drawHunterBody(ctx, e, fc, flash) {
  const dead = e.deathPose !== undefined;
  const charge = dead ? 0 : Math.min(1, Math.max(0, e.sniperCharge || (e.combatState === 'WINDUP' ? 0.90 : 0)));
  const braced = charge > 0.35;
  const phase = fc * animationFrequency;
  const stride = (dead || braced) ? 0 : Math.sin(phase);
  const lift = (dead || braced) ? 0 : Math.abs(Math.cos(phase));
  const bob = (dead || braced) ? 0 : -lift * 0.04;

  const [hcL, hcM, hcS] = flashRamp(flash, ...HUNTER_CLOAK);
  const [shL, shM, shS] = flashRamp(flash, ...SHAWL_OBS);
  const [ldL, ldM, ldS] = flashRamp(flash, ...LEATHER_DARK);
  const [mkL, mkM, mkS] = flashRamp(flash, ...MASK_IRON);
  const [bsL, bsM] = flashRamp(flash, ...BOW_STEEL);
  const [etL, etM, etD] = flashRamp(flash, ...ETHER_GLOW);

  // 1. Stealth leather boots (real stepping gait or braced sniper stance)
  const bx = braced ? -0.46 : (-0.36 - stride * 0.16);
  const fx = braced ? 0.14 : (0.04 + stride * 0.16);
  const bLift = braced ? 0 : Math.max(0, -stride) * 0.06;
  const fLift = braced ? 0 : Math.max(0, stride) * 0.06;

  shadedPoly(ctx, [[bx - 0.12, 0.68 - bLift], [bx + 0.10, 0.68 - bLift], [bx + 0.14, 0.94 - bLift], [bx - 0.16, 0.94 - bLift]], ldM, ldS, '#0a070d', INK, 0.042);
  shadedPoly(ctx, [[fx - 0.10, 0.68 - fLift], [fx + 0.12, 0.68 - fLift], [fx + 0.22, 0.94 - fLift], [fx - 0.12, 0.94 - fLift]], ldL, ldM, ldS, INK, 0.042);

  ctx.save();
  ctx.translate(0, bob);

  // 2. Angled back quiver with 3 violet-fletched ether arrows peeking over shoulder
  if (!flash) {
    for (const [ax, ay] of [[-0.56, -0.58], [-0.46, -0.66], [-0.36, -0.58]]) {
      inkLine(ctx, [[ax + 0.14, ay + 0.24], [ax - 0.08, ay - 0.12]], '#3a2c4a', 0.044);
      poly(ctx, [[ax - 0.10, ay - 0.14], [ax - 0.02, ay - 0.06], [ax - 0.13, ay - 0.03]], etM, INK, 0.022);
      poly(ctx, [[ax - 0.10, ay - 0.14], [ax - 0.03, ay - 0.15], [ax + 0.01, ay - 0.06]], etL, INK, 0.020);
    }
  }
  ctx.save();
  ctx.translate(-0.46, -0.14);
  ctx.rotate(-0.48);
  shadedPoly(ctx, [[-0.12, -0.34], [0.12, -0.34], [0.10, 0.36], [-0.10, 0.36]], ldL, ldM, ldS, INK, 0.042);
  if (!flash) {
    inkLine(ctx, [[-0.11, -0.22], [0.11, -0.22]], bsL, 0.036);
    inkLine(ctx, [[-0.10, 0.12], [0.10, 0.12]], bsM, 0.032);
  }
  ctx.restore();

  // 3. Asymmetrical twilight-amethyst hunter cloak (100% clipped!)
  const traceCloak = (c) => {
    c.moveTo(-0.46, -0.40);
    c.lineTo(0.20, -0.38);
    c.lineTo(0.28, 0.20);
    c.lineTo(0.22 + stride * 0.05, 0.78);
    c.lineTo(0.02, 0.56);
    c.lineTo(-0.14 - stride * 0.06, 0.84);
    c.lineTo(-0.34, 0.60);
    c.lineTo(-0.60 + stride * 0.06, 0.80);
    c.lineTo(-0.54, 0.18);
    c.closePath();
  };
  pathFillStroke(ctx, traceCloak, makeLinearGrad(ctx, -0.60, -0.40, 0.28, 0.84, hcL, hcM, hcS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceCloak(ctx);
    ctx.clip();

    // Right deep shadow fold
    poly(ctx, [[-0.02, -0.44], [0.34, -0.44], [0.34, 0.90], [-0.08, 0.90]], 'rgba(10, 4, 20, 0.50)', null, 0);
    // Vertical drapery highlights & creases
    inkLine(ctx, [[-0.42, -0.18], [-0.48, 0.72]], 'rgba(196, 152, 240, 0.28)', 0.034);
    inkLine(ctx, [[-0.22, -0.16], [-0.26, 0.66]], INK_SOFT, 0.030);

    // Diagonal dark-leather quiver baldric strap + iron buckle
    shadedPoly(ctx, [[-0.46, -0.36], [-0.30, -0.42], [0.28, 0.18], [0.16, 0.28]], ldL, ldM, ldS, INK, 0.034);
    shadedPoly(ctx, [[-0.12, -0.10], [0.00, -0.16], [0.06, -0.04], [-0.06, 0.02]], bsL, bsM, '#151821', INK, 0.024);

    // Dark asymmetrical shoulder shawl capelet
    shadedPoly(ctx, [[-0.50, -0.42], [0.24, -0.40], [0.26, -0.18], [0.02, -0.08], [-0.22, -0.20], [-0.56, -0.10]], shL, shM, shS, INK, 0.038);
    inkLine(ctx, [[-0.50, -0.14], [-0.22, -0.23], [0.02, -0.12], [0.22, -0.20]], etD, 0.024);

    ctx.restore();
  }
  pathFillStroke(ctx, traceCloak, null, INK, 0.052);

  // 4. Tapered hunter hood & "Olho da Seita Cega" ceremonial iron mask
  const traceHood = (c) => {
    c.moveTo(-0.52, -0.36);
    c.lineTo(-0.34, -0.94);
    c.quadraticCurveTo(-0.08, -1.24, 0.16, -0.96);
    c.lineTo(0.28, -0.52);
    c.lineTo(0.18, -0.32);
    c.lineTo(-0.38, -0.32);
    c.closePath();
  };
  pathFillStroke(ctx, traceHood, makeLinearGrad(ctx, -0.52, -1.16, 0.28, -0.32, hcL, hcM, hcS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceHood(ctx);
    ctx.clip();
    poly(ctx, [[0.00, -1.22], [0.34, -1.22], [0.34, -0.28], [-0.04, -0.28]], 'rgba(12, 5, 24, 0.42)', null, 0);
    inkLine(ctx, [[-0.36, -0.84], [-0.08, -1.08], [0.12, -0.92]], 'rgba(206, 166, 250, 0.44)', 0.034);
    ctx.restore();
  }
  pathFillStroke(ctx, traceHood, null, INK, 0.052);

  if (!flash) {
    // Recessed dark cavity
    poly(ctx, [[-0.16, -0.82], [0.12, -0.84], [0.24, -0.58], [0.16, -0.36], [-0.14, -0.38]], '#09060e', null, 0);
    // Forged dark-iron ceremonial mask of the Blind Sect
    shadedPoly(ctx, [[-0.10, -0.78], [0.16, -0.76], [0.22, -0.54], [0.12, -0.39], [-0.06, -0.42]], mkL, mkM, mkS, INK, 0.034);
    // Sealed eye ritual scars etched into iron mask
    inkLine(ctx, [[-0.04, -0.56], [0.06, -0.59]], '#141720', 0.028);
    inkLine(ctx, [[0.10, -0.59], [0.19, -0.56]], '#141720', 0.026);
    // Glowing vertical third-eye ether diamond sigil on brow
    const eyeFill = charge > 0.75 ? etL : etM;
    drawDiamond(ctx, 0.08, -0.68, charge > 0.75 ? 0.048 : 0.038, charge > 0.75 ? 0.086 : 0.068, eyeFill, etD, 0.020);
    ctx.beginPath();
    ctx.arc(0.08, -0.68, 0.016, 0, Math.PI * 2);
    ctx.fillStyle = '#ffffff';
    ctx.fill();
  } else {
    drawDiamond(ctx, 0.08, -0.68, 0.042, 0.074, '#ffffff', INK, 0.024);
  }

  ctx.restore();
  return bob;
}

function drawAimedBowAndArms(ctx, e, bob, flash) {
  const dead = e.deathPose !== undefined;
  const charge = dead ? 0 : Math.min(1, Math.max(0, e.sniperCharge || (e.combatState === 'WINDUP' ? 0.90 : 0)));
  const highCharge = charge > 0.75;

  const [shL, shM, shS] = flashRamp(flash, ...SHAWL_OBS);
  const [ldL, ldM, ldS] = flashRamp(flash, ...LEATHER_DARK);
  const [bbL, bbM, bbS] = flashRamp(flash, ...BOW_BONE);
  const [bsL, bsM, bsS] = flashRamp(flash, ...BOW_STEEL);
  const [etL, etM, etD] = flashRamp(flash, ...ETHER_GLOW);

  ctx.save();
  ctx.translate(0, -0.10 + bob);
  if (dead) ctx.rotate(dead * 0.2);

  // 1. Bow arm extending straight forward to riser grip at (0.76, 0)
  inkLine(ctx, [[0.06, -0.02], [0.70, 0]], INK, 0.19);
  inkLine(ctx, [[0.06, -0.02], [0.70, 0]], shM, 0.11);
  if (!flash) {
    inkLine(ctx, [[0.10, -0.04], [0.64, -0.025]], shL, 0.032);
    // Steel bracer cuff
    poly(ctx, [[0.48, -0.068], [0.64, -0.068], [0.64, 0.068], [0.48, 0.068]], bsM, INK, 0.026);
  }
  // Gloved grip hand wrapping around bow riser
  shadedPoly(ctx, [[0.66, -0.075], [0.82, -0.075], [0.83, 0.075], [0.66, 0.075]], ldL, ldM, ldS, INK, 0.032);

  // 2. Dynamic tensioned ether bowstring (behind arrow)
  const pull = 0.42 - charge * 0.44;
  ctx.strokeStyle = flash ? '#ffffff' : (highCharge ? etL : etM);
  ctx.lineWidth = highCharge ? 0.056 : 0.042;
  ctx.beginPath();
  ctx.moveTo(0.48, -0.92);
  ctx.lineTo(pull, 0);
  ctx.lineTo(0.48, 0.92);
  ctx.stroke();

  // 3. Carved pale-bone & obsidian-steel recurve longbow limbs
  const traceBow = (c) => {
    c.moveTo(0.48, -0.92);
    c.quadraticCurveTo(0.68, -0.78, 0.72, -0.52);
    c.quadraticCurveTo(0.76, -0.26, 0.76, 0);
    c.quadraticCurveTo(0.76, 0.26, 0.72, 0.52);
    c.quadraticCurveTo(0.68, 0.78, 0.48, 0.92);
  };
  ctx.save();
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  ctx.beginPath();
  traceBow(ctx);
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.19;
  ctx.stroke();
  ctx.strokeStyle = bbM;
  ctx.lineWidth = 0.105;
  ctx.stroke();
  if (!flash) {
    ctx.beginPath();
    traceBow(ctx);
    ctx.strokeStyle = bbL;
    ctx.lineWidth = 0.040;
    ctx.stroke();
    // Recurve dark-steel limb tips & subtle ether rune notches
    for (const s of [-1, 1]) {
      shadedPoly(ctx, [[0.44, s * 0.95], [0.54, s * 0.90], [0.58, s * 0.79], [0.49, s * 0.84]], bsL, bsM, bsS, INK, 0.026);
      inkLine(ctx, [[0.67, s * 0.44], [0.75, s * 0.42]], etD, 0.028);
      inkLine(ctx, [[0.70, s * 0.30], [0.77, s * 0.29]], etM, 0.024);
    }
    // Steel center riser wrap
    shadedPoly(ctx, [[0.70, -0.15], [0.82, -0.15], [0.82, 0.15], [0.70, 0.15]], bsL, bsM, bsS, INK, 0.032);
  }
  ctx.restore();

  // 4. Faceted crystal ether arrow & drawing hand
  if (!dead) {
    const tip = 1.30 - charge * 0.14;
    // Arrow shaft
    inkLine(ctx, [[pull, 0], [tip - 0.04, 0]], INK, 0.095);
    inkLine(ctx, [[pull, 0], [tip - 0.04, 0]], highCharge ? etL : etM, 0.048);
    // Glowing fletching vanes at tail
    if (!flash) {
      poly(ctx, [[pull + 0.02, 0], [pull + 0.16, -0.09], [pull + 0.22, -0.02]], highCharge ? etL : etM, INK, 0.022);
      poly(ctx, [[pull + 0.02, 0], [pull + 0.16, 0.09], [pull + 0.22, 0.02]], etD, INK, 0.022);
    }
    // Faceted crystal arrowhead
    shadedPoly(
      ctx,
      [[tip - 0.14, -0.14], [tip + 0.24, 0], [tip - 0.14, 0.14], [tip - 0.04, 0]],
      highCharge ? etL : etM, etM, etD, INK, 0.034
    );
    if (!flash) {
      poly(ctx, [[tip - 0.10, -0.09], [tip + 0.18, 0], [tip - 0.02, 0]], 'rgba(255, 255, 255, 0.48)', null, 0);
      if (highCharge) {
        drawDiamond(ctx, tip + 0.10, -0.18, 0.034, 0.048, etL, etD, 0.016);
        drawDiamond(ctx, tip + 0.10, 0.18, 0.034, 0.048, etL, etD, 0.016);
      }
    }
    // Sculpted gloved drawing hand pulling string at (pull - 0.04, 0)
    shadedPoly(ctx, [[pull - 0.11, -0.06], [pull + 0.04, -0.055], [pull + 0.04, 0.055], [pull - 0.11, 0.06]], ldL, ldM, ldS, INK, 0.028);
  }

  ctx.restore();
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  beginSkin(ctx, e);
  const bob = drawHunterBody(ctx, e, fc, flash);
  drawAimedBowAndArms(ctx, e, bob, flash);
  endSkin(ctx);
}

export function drawBody(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  beginSkin(ctx, e);
  drawHunterBody(ctx, e, fc, flash);
  endSkin(ctx);
}

export function drawDying(de, t, R) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, t * 4);
  ctx.rotate(t * 0.25);
  draw({ ...de, radius: R });
  ctx.restore();
}
