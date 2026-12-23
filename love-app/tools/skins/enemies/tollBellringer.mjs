/**
 * love-app/tools/skins/enemies/tollBellringer.mjs
 * #30 — Arauto do Sino Fúnebre (TOLL_BELLRINGER) — Lote 7: Culto Sombrio & Runas Arcanas (2/6)
 * Neo-Arcane / Gothic Ink overhaul ("Acólito da Marcha dos Condenados", facing +X):
 * - Renegade monastic bell-bearer (liturgical cousin to #29 NECRO, 100% distinct in sepia/burgundy + bronze!)
 * - Monk shifted left (-0.14 X) so hood & golden eyes have clean air separation from the front staff
 * - Hunched tattered monastic sepia habit (100% clipped ctx.clip() + INK re-stroke!) with deep
 *   burgundy liturgical scapular, knotted gold waist rope & sandaled feet in real walking stride
 * - Deep pointed gothic hood exposing contained golden-amber slit eyes (replaces empty black cavity!)
 * - Cool forged dark-iron cathedral bell-crosier rising vertically in front of the monk with gothic
 *   spear/cross finial, tarnished-brass collars & curved wrought-iron crook to suspension hook
 * - ONE unmistakable draped sepia sleeve (natural elbow bend + flared cuff) & sculpted bony hand
 *   wrapping physically around the iron bell-crosier shaft at chest height
 * - Aged-bronze funeral bell (0.90x) suspended from iron hook with subtle verdigris patina,
 *   horizontal relief bands, glowing gothic rune & heavy forged-iron swinging clapper
 * - Fixes legacy WINDUP bug (driven by combatState === 'WINDUP', bellTimer > 88, or rangedCastTimer > 0)
 *   and adds crisp geometric golden resonance waves radiating from the struck bell lip!
 *
 * Envelope guardrail: baseRadius=15, MOB_CELL=160, prefScale=2.5333, maxHalf=72 px (1.8947 R).
 * All pixels across all 7 frames (CHASE:0..5, WINDUP:0) stay strictly inside
 * X ∈ [-1.18, +1.56], Y ∈ [-1.40, +1.16] so scaleFactor=2.5333 locks uniformly.
 */

import { getSkinCtx, getSkinFrameCount } from '../skinContext.mjs';
import {
  INK,
  INK_SOFT,
  BONE_LIGHT,
  BONE_MID,
  BONE_DARK,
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

export const animationFrequency = 0.18;

const HABIT_SEPIA = ['#6b4c30', '#3d2817', '#1a1009'];
const SCAPULAR_WINE = ['#7a2538', '#471220', '#1f070e'];
const BELL_BRONZE = ['#e6b84c', '#a8781d', '#4f3309'];
const VERDIGRIS = 'rgba(72, 148, 128, 0.36)';
const IRON_DARK = ['#8c99ab', '#4b525e', '#1e232d'];
const TOLL_GOLD = ['#fff6c4', '#ffd54f', '#d48b17'];

function drawFeet(ctx, stride, ringing, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const bx = ringing ? -0.72 : (-0.64 - stride * 0.16);
  const fx = ringing ? -0.16 : (-0.20 + stride * 0.16);
  const bLift = ringing ? 0 : Math.max(0, -stride) * 0.06;
  const fLift = ringing ? 0 : Math.max(0, stride) * 0.06;

  shadedPoly(ctx, [[bx - 0.14, 0.84 - bLift], [bx + 0.10, 0.84 - bLift], [bx + 0.14, 1.00 - bLift], [bx - 0.16, 1.00 - bLift]], irM, irS, '#080a0e', INK, 0.044);
  shadedPoly(ctx, [[fx - 0.12, 0.84 - fLift], [fx + 0.14, 0.84 - fLift], [fx + 0.22, 1.00 - fLift], [fx - 0.14, 1.00 - fLift]], irM, irS, '#080a0e', INK, 0.044);
}

function drawFuneralBell(ctx, hookX, hookY, bellRot, clapperX, ringing, flash) {
  const [bbL, bbM, bbS] = flashRamp(flash, ...BELL_BRONZE);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [tgL, tgM] = flashRamp(flash, ...TOLL_GOLD);

  ctx.save();
  ctx.translate(hookX, hookY);
  ctx.rotate(bellRot);
  ctx.scale(0.90, 0.90);

  // Suspension iron ring loop
  ctx.beginPath();
  ctx.arc(0, 0.02, 0.11, 0, Math.PI * 2);
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.095;
  ctx.stroke();
  ctx.strokeStyle = irL;
  ctx.lineWidth = 0.04;
  ctx.stroke();

  // Heavy forged-iron swinging clapper hanging slightly below lip
  const cy = 1.06;
  inkLine(ctx, [[0, 0.72], [clapperX, cy]], INK, 0.08);
  ctx.beginPath();
  ctx.arc(clapperX, cy, 0.115, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, clapperX - 0.1, cy - 0.1, clapperX + 0.1, cy + 0.1, irL, irM, irS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.042;
  ctx.stroke();

  // Bell crown cap
  shadedPoly(ctx, [[-0.16, 0.04], [0.16, 0.04], [0.22, 0.18], [-0.22, 0.18]], bbL, bbM, bbS, INK, 0.042);

  // Aged-bronze funeral bell body (100% clipped!)
  const traceBell = (c) => {
    c.moveTo(-0.22, 0.16);
    c.quadraticCurveTo(-0.34, 0.34, -0.36, 0.62);
    c.quadraticCurveTo(-0.40, 0.84, -0.56, 0.96);
    c.lineTo(-0.56, 1.04);
    c.lineTo(0.56, 1.04);
    c.lineTo(0.56, 0.96);
    c.quadraticCurveTo(0.40, 0.84, 0.36, 0.62);
    c.quadraticCurveTo(0.34, 0.34, 0.22, 0.16);
    c.closePath();
  };
  pathFillStroke(ctx, traceBell, makeLinearGrad(ctx, -0.56, 0.16, 0.56, 1.04, bbL, bbM, bbS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceBell(ctx);
    ctx.clip();

    // Right deep metallic shadow plane
    poly(ctx, [[0.04, 0.14], [0.60, 0.14], [0.60, 1.08], [0.04, 1.08]], 'rgba(42, 24, 6, 0.44)', null, 0);
    // Sunlit left sheen rib
    poly(ctx, [[-0.24, 0.16], [-0.14, 0.16], [-0.26, 0.84], [-0.42, 0.94], [-0.36, 0.62]], 'rgba(255, 244, 196, 0.32)', null, 0);
    // Subtle antique verdigris patina accents along crown & sound-bow groove
    poly(ctx, [[-0.28, 0.16], [0.28, 0.16], [0.34, 0.30], [-0.34, 0.30]], VERDIGRIS, null, 0);
    poly(ctx, [[-0.58, 0.88], [0.58, 0.88], [0.58, 0.94], [-0.58, 0.94]], VERDIGRIS, null, 0);

    // Horizontal relief molding bands
    inkLine(ctx, [[-0.36, 0.34], [0.36, 0.34]], '#5e3c0d', 0.036);
    inkLine(ctx, [[-0.48, 0.88], [0.48, 0.88]], ringing ? tgL : '#5e3c0d', ringing ? 0.048 : 0.036);

    // Carved gothic liturgical rune in bell center (lights up gold when tolling!)
    const runeCol = ringing ? tgL : '#4a2e08';
    const runeW = ringing ? 0.056 : 0.038;
    inkLine(ctx, [[0, 0.44], [0, 0.78]], runeCol, runeW);
    inkLine(ctx, [[-0.14, 0.56], [0.14, 0.56]], runeCol, runeW);
    inkLine(ctx, [[-0.08, 0.72], [0, 0.80], [0.08, 0.72]], runeCol, runeW * 0.78);
    if (ringing) {
      inkLine(ctx, [[0, 0.44], [0, 0.78]], tgM, 0.022);
    }

    ctx.restore();
  }
  pathFillStroke(ctx, traceBell, null, INK, 0.052);

  // Dark mouth rim shadow line
  if (!flash) {
    inkLine(ctx, [[-0.50, 1.00], [0.50, 1.00]], '#261708', 0.042);
  }

  ctx.restore();
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const ringing = !dead && ((e.bellTimer || 0) > 88 || (e.rangedCastTimer || 0) > 0 || e.combatState === 'WINDUP');

  const phase = fc * animationFrequency;
  const stride = dead ? 0 : Math.sin(phase);
  const lift = dead ? 0 : Math.abs(Math.cos(phase));
  const bob = dead ? 0 : (ringing ? -0.05 : -lift * 0.055);

  const [hbL, hbM, hbS] = flashRamp(flash, ...HABIT_SEPIA);
  const [scL, scM, scS] = flashRamp(flash, ...SCAPULAR_WINE);
  const [bbL, bbM] = flashRamp(flash, ...BELL_BRONZE);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [bnL, bnM, bnD] = flashRamp(flash, BONE_LIGHT, BONE_MID, BONE_DARK);
  const [tgL, tgM] = flashRamp(flash, ...TOLL_GOLD);

  beginSkin(ctx, e);

  // 1. Sandaled monastic feet stepping beneath tattered hem (monk shifted -0.14 X)
  drawFeet(ctx, stride, ringing, flash);

  ctx.save();
  ctx.translate(0, bob);

  // 2. Hunched monastic habit & deep burgundy scapular (100% clipped, shifted -0.14 X!)
  const traceHabit = (c) => {
    c.moveTo(-0.76, -0.42);
    c.lineTo(-0.32, -0.50);
    c.lineTo(0.04, -0.34);
    c.lineTo(0.12, 0.42);
    c.lineTo(0.04 + stride * 0.06, 0.90);
    c.lineTo(-0.22, 0.80);
    c.lineTo(-0.48 - stride * 0.08, 0.92);
    c.lineTo(-0.70, 0.80);
    c.lineTo(-0.92 + stride * 0.06, 0.90);
    c.lineTo(-0.84, 0.22);
    c.closePath();
  };
  pathFillStroke(ctx, traceHabit, makeLinearGrad(ctx, -0.92, -0.50, 0.12, 0.92, hbL, hbM, hbS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceHabit(ctx);
    ctx.clip();

    // Right shadow fold
    poly(ctx, [[-0.22, -0.54], [0.18, -0.54], [0.18, 0.98], [-0.28, 0.98]], 'rgba(14, 8, 6, 0.46)', null, 0);
    // Vertical drapery creases
    inkLine(ctx, [[-0.62, -0.20], [-0.72, 0.78]], INK_SOFT, 0.032);
    inkLine(ctx, [[-0.44, -0.26], [-0.48, 0.84]], 'rgba(155, 118, 82, 0.28)', 0.032);

    // Deep burgundy liturgical scapular apron edged in tarnished gold
    shadedPoly(ctx, [[-0.36, -0.42], [0.02, -0.34], [0.00, 0.72], [-0.40, 0.70]], scL, scM, scS, INK, 0.034);
    inkLine(ctx, [[-0.36, 0.64], [-0.02, 0.66]], bbM, 0.03);
    inkLine(ctx, [[-0.18, -0.10], [-0.18, 0.34]], bbM, 0.026);
    inkLine(ctx, [[-0.28, 0.08], [-0.08, 0.08]], bbM, 0.026);

    // Knotted gold waist rope cord + swaying tassel
    inkLine(ctx, [[-0.86, 0.14], [0.10, 0.18]], bbL, 0.048);
    inkLine(ctx, [[-0.86, 0.14], [0.10, 0.18]], '#52340b', 0.014);
    inkLine(ctx, [[-0.32, 0.16], [-0.38 - stride * 0.06, 0.48]], bbM, 0.034);

    ctx.restore();
  }
  pathFillStroke(ctx, traceHabit, null, INK, 0.054);

  // 3. Deep pointed gothic monk hood & contained golden slit eyes (completely unobstructed!)
  const traceHood = (c) => {
    c.moveTo(-0.76, -0.40);
    c.lineTo(-0.60, -0.96);
    c.quadraticCurveTo(-0.32, -1.24, -0.06, -1.04);
    c.lineTo(0.08, -0.58);
    c.lineTo(-0.06, -0.30);
    c.lineTo(-0.62, -0.30);
    c.closePath();
  };
  pathFillStroke(ctx, traceHood, makeLinearGrad(ctx, -0.76, -1.16, 0.08, -0.30, hbL, hbM, hbS), INK, 0.054);

  if (!flash) {
    // Hood fold highlight
    inkLine(ctx, [[-0.56, -0.88], [-0.32, -1.10], [-0.12, -0.98]], 'rgba(176, 134, 92, 0.34)', 0.034);
    // Dark recessed face cavity
    poly(ctx, [[-0.28, -0.78], [-0.04, -0.74], [0.00, -0.44], [-0.24, -0.36], [-0.36, -0.52]], '#0a070d', null, 0);
    // Contained golden-amber monk eye slits
    const eyeCol = ringing ? tgL : tgM;
    const eyeW = ringing ? 0.072 : 0.055;
    inkLine(ctx, [[-0.24, -0.58], [-0.12, -0.55]], eyeCol, eyeW);
    inkLine(ctx, [[-0.08, -0.55], [-0.02, -0.57]], eyeCol, eyeW * 0.85);
    ctx.beginPath();
    ctx.arc(-0.18, -0.56, 0.018, 0, Math.PI * 2);
    ctx.fillStyle = '#ffffff';
    ctx.fill();
  }

  // 4. Cool forged dark-iron cathedral bell-crosier standing cleanly in front of the monk
  const bfx = ringing ? 0.08 : 0.02;
  const bfy = 0.90;
  const gx = ringing ? 0.22 : 0.14;
  const gy = ringing ? -0.16 : -0.06;
  const tx = ringing ? 0.30 : 0.22;
  const ty = ringing ? -1.10 : -1.02;
  const hookX = ringing ? 0.72 : 0.68;
  const hookY = ringing ? -0.96 : -0.88;

  const traceCrook = (c) => {
    c.moveTo(tx, ty);
    c.quadraticCurveTo(tx + 0.24, ty - 0.14, hookX, hookY - 0.02);
  };

  // Wrought-iron corner brace under the arch bend
  inkLine(ctx, [[tx - 0.01, ty + 0.22], [tx + 0.22, ty - 0.03]], INK, 0.082);
  inkLine(ctx, [[tx - 0.01, ty + 0.22], [tx + 0.22, ty - 0.03]], irM, 0.038);

  // Curved wrought-iron crook arm
  ctx.save();
  ctx.lineCap = 'round';
  ctx.beginPath();
  traceCrook(ctx);
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.132;
  ctx.stroke();
  ctx.strokeStyle = irM;
  ctx.lineWidth = 0.068;
  ctx.stroke();
  if (!flash) {
    ctx.beginPath();
    ctx.moveTo(tx + 0.01, ty - 0.02);
    ctx.quadraticCurveTo(tx + 0.24, ty - 0.16, hookX - 0.01, hookY - 0.04);
    ctx.strokeStyle = irL;
    ctx.lineWidth = 0.022;
    ctx.stroke();
  }
  ctx.restore();

  // Suspension hook dropping to bell ring
  inkLine(ctx, [[hookX, hookY - 0.02], [hookX, hookY + 0.04]], INK, 0.09);
  inkLine(ctx, [[hookX, hookY - 0.02], [hookX, hookY + 0.04]], irL, 0.040);

  // Main forged-iron vertical shaft
  inkLine(ctx, [[bfx, bfy], [tx, ty]], INK, 0.135);
  inkLine(ctx, [[bfx, bfy], [tx, ty]], irM, 0.072);
  if (!flash) {
    inkLine(ctx, [[bfx - 0.018, bfy - 0.02], [tx - 0.018, ty + 0.02]], irL, 0.024);
  }

  // Gothic spear/cross finial atop bend
  inkLine(ctx, [[tx, ty], [tx, ty - 0.14]], INK, 0.088);
  inkLine(ctx, [[tx - 0.085, ty - 0.07], [tx + 0.085, ty - 0.07]], INK, 0.076);
  inkLine(ctx, [[tx, ty], [tx, ty - 0.135]], irM, 0.042);
  inkLine(ctx, [[tx - 0.078, ty - 0.07], [tx + 0.078, ty - 0.07]], irL, 0.032);

  // Iron butt ferrule cap at base of shaft
  shadedPoly(ctx, [[bfx - 0.065, bfy - 0.04], [bfx + 0.065, bfy - 0.04], [bfx + 0.045, bfy + 0.08], [bfx - 0.045, bfy + 0.08]], irM, irS, '#0d1016', INK, 0.034);

  // Tarnished-brass collar rings banding shaft above and below grip hand
  if (!flash) {
    const shaftAng = Math.atan2(tx - bfx, -(ty - bfy));
    for (const dy of [-0.17, 0.16]) {
      const cy = gy + dy;
      const frac = (bfy - cy) / (bfy - ty);
      const cx = bfx + (tx - bfx) * frac;
      ctx.save();
      ctx.translate(cx, cy);
      ctx.rotate(shaftAng);
      poly(ctx, [[-0.072, -0.036], [0.072, -0.036], [0.072, 0.036], [-0.072, 0.036]], bbM, INK, 0.026);
      inkLine(ctx, [[-0.052, -0.012], [0.052, -0.012]], bbL, 0.016);
      ctx.restore();
    }
  }

  // 5. ONE unmistakable draped sepia sleeve (natural bent elbow + flared cuff)
  const traceSleeve = (c) => {
    c.moveTo(-0.46, -0.30);
    c.quadraticCurveTo(-0.42, -0.04, -0.30, 0.09);
    c.lineTo(gx - 0.08, gy + 0.11);
    c.lineTo(gx - 0.09, gy - 0.07);
    c.lineTo(-0.22, -0.09);
    c.lineTo(-0.26, -0.30);
    c.closePath();
  };
  pathFillStroke(ctx, traceSleeve, makeLinearGrad(ctx, -0.46, -0.30, gx - 0.08, gy + 0.11, hbL, hbM, hbS), null, 0);
  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceSleeve(ctx);
    ctx.clip();
    // Sleeve underside shadow fold & inner elbow crease
    poly(ctx, [[-0.48, -0.04], [gx, gy + 0.16], [gx, gy + 0.02], [-0.28, -0.01]], 'rgba(14, 8, 6, 0.42)', null, 0);
    inkLine(ctx, [[-0.36, -0.18], [-0.26, 0.01], [gx - 0.10, gy + 0.02]], 'rgba(176, 134, 92, 0.30)', 0.024);
    // Tarnished gold liturgical cuff trim
    inkLine(ctx, [[gx - 0.11, gy - 0.07], [gx - 0.10, gy + 0.11]], bbM, 0.030);
    ctx.restore();
  }
  pathFillStroke(ctx, traceSleeve, null, INK, 0.046);

  // 6. ONE sculpted bony hand wrapping physically OVER the iron bell-crosier shaft
  // Thumb knuckle bracing upper-left behind shaft
  shadedPoly(ctx, [[gx - 0.09, gy - 0.08], [gx - 0.01, gy - 0.11], [gx + 0.01, gy - 0.03], [gx - 0.08, gy - 0.02]], bnL, bnM, bnD, INK, 0.030);
  // Palm & 3 curled knuckles gripping firmly across front of the iron pole
  shadedPoly(ctx, [[gx - 0.075, gy - 0.045], [gx + 0.085, gy - 0.055], [gx + 0.095, gy + 0.07], [gx - 0.065, gy + 0.08]], bnL, bnM, bnD, INK, 0.034);
  if (!flash) {
    inkLine(ctx, [[gx - 0.03, gy - 0.015], [gx + 0.085, gy - 0.02]], INK_SOFT, 0.022);
    inkLine(ctx, [[gx - 0.025, gy + 0.022], [gx + 0.088, gy + 0.018]], INK_SOFT, 0.022);
    inkLine(ctx, [[gx - 0.02, gy + 0.054], [gx + 0.082, gy + 0.052]], INK_SOFT, 0.018);
  }

  // 7. Aged-bronze funeral bell pivoted from wrought-iron hook (clear air gap from staff!)
  const bellRot = dead ? -dead * 0.5 : (ringing ? -0.20 : (Math.sin(phase) * 0.11));
  const clapperX = ringing ? 0.22 : (-Math.sin(phase) * 0.12);
  drawFuneralBell(ctx, hookX, hookY + 0.02, bellRot, clapperX, ringing, flash);

  // 8. Baked crisp golden sonic resonance waves on WINDUP:0 (strictly inside X <= 1.54!)
  if (ringing && !flash) {
    ctx.strokeStyle = tgM;
    ctx.lineWidth = 0.060;
    ctx.beginPath();
    ctx.arc(1.18, -0.04, 0.18, -0.95, 0.85);
    ctx.stroke();

    ctx.strokeStyle = tgL;
    ctx.lineWidth = 0.040;
    ctx.beginPath();
    ctx.arc(1.18, -0.04, 0.34, -0.82, 0.72);
    ctx.stroke();
  }

  ctx.restore();
  endSkin(ctx);
}

export function drawDying(de, t, R) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, t * 4);
  ctx.rotate(t * 0.22);
  draw({ ...de, radius: R });
  ctx.restore();
}
