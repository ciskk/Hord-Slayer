/**
 * love-app/tools/skins/enemies/trailCrawler.mjs
 * #8 — Rastejador Peçonhento (TRAIL_CRAWLER) — Lote 3: Praga, Vermes & Parasitas
 * Neo-Arcane / Gothic Ink overhaul (top-down crawler facing +X):
 * - 4 curved overlapping dark teal-moss chitin tergite plates with dorsal keel ridges
 *   and lateral chitin spikes (replaces flat rectangular trapezoids)
 * - 8 tapered articulated femur+tibia legs (unified curved polygons, zero crossing straws!)
 *   with smooth low-amplitude wave gait so adjacent legs never collide
 * - Integrated bubbling acid gland cradled inside a dark chitin collar socket, with crisp
 *   internal bubbles & trailing venom drop at the caudal stinger (communicates acid trail!)
 * - Armored cephalic shield, sweeping curved antennae, recessed amber-acid compound eyes,
 *   and serrated ivory mandibles tipped with venom
 * - Expressive WINDUP pose (coiled body, swollen glowing acid sac, wide-open mandibles
 *   with venom strand) distinct from CHASE!
 *
 * Envelope guardrail: baseRadius=13, MOB_CELL=160, prefScale=2.8, maxHalf=72 px (1.978 u).
 * All pixels across all 7 frames stay inside [-1.72..+1.68] x [-1.38..+1.38] so
 * scaleFactor=2.8 stays locked uniformly.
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

const CHITIN = ['#26a382', '#0f5c4f', '#062624'];
const CHITIN_DARK = ['#176e5a', '#0a3a34', '#041818'];
const LEG = ['#1b6355', '#0b3630', '#041616'];
const ACID = ['#b8ff4d', '#4ce05a', '#166b38'];
const ACID_HOT = ['#e2ff75', '#7eff54', '#1d8a3f'];
const BONE = [BONE_LIGHT, BONE_MID, BONE_DARK];

function drawLeg(ctx, baseX, baseY, pair, side, phase, windup, flash) {
  const [lL, lM, lS] = flashRamp(flash, ...LEG);
  const s = Math.sin(phase + pair * 1.45 + (side < 0 ? Math.PI : 0));
  const c = Math.cos(phase + pair * 1.45 + (side < 0 ? Math.PI : 0));

  // Controlled stride so neighboring legs never overlap or cross!
  const sweep = windup ? -0.14 : c * 0.14;
  const reach = windup ? 0.94 : 0.98 + Math.max(0, s) * 0.08;
  const hipX = baseX;
  const hipY = baseY + side * 0.24;

  // Slightly rake back pairs rearward and front pair forward
  const rake = (1.2 - pair) * 0.12;
  const kneeX = hipX - 0.08 + rake * 0.4 + sweep * 0.45;
  const kneeY = side * (0.58 * reach);
  const tipX = hipX + 0.04 + rake + sweep;
  const tipY = side * (1.02 * reach);

  const dx = tipX - kneeX;
  const dy = tipY - kneeY;
  const kAng = Math.atan2(dy, dx);
  const knx = -Math.sin(kAng);
  const kny = Math.cos(kAng);

  // Unified curved tapered femur -> sharp claw tibia (smooth outer & inner bends)
  const wK = 0.062;
  pathFillStroke(
    ctx,
    (ctx2) => {
      ctx2.moveTo(hipX - 0.07, hipY - side * 0.02);
      ctx2.lineTo(kneeX - knx * wK * side, kneeY - kny * wK * side);
      ctx2.lineTo(tipX, tipY);
      ctx2.lineTo(kneeX + knx * wK * side, kneeY + kny * wK * side);
      ctx2.lineTo(hipX + 0.07, hipY - side * 0.02);
      ctx2.closePath();
    },
    makeLinearGrad(ctx, hipX, hipY, tipX, tipY, lL, lM, lS),
    INK,
    0.06
  );

  if (!flash) {
    // Crisp small chitin highlight along upper femur
    inkLine(
      ctx,
      [[hipX, hipY + side * 0.06], [kneeX, kneeY - side * 0.05]],
      'rgba(130, 226, 200, 0.28)',
      0.026
    );
  }
}

function drawCaudalStinger(ctx, tailY, windup, flash) {
  const [dL, dM, dS] = flashRamp(flash, ...CHITIN_DARK);
  const [aL, aM, aS] = flashRamp(flash, ...(windup ? ACID_HOT : ACID));

  ctx.save();
  ctx.translate(-1.12, tailY);

  // Twin curved posterior cerci (tail pincers)
  for (const side of [-1, 1]) {
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.02, side * 0.14);
        c.quadraticCurveTo(-0.20, side * 0.26, -0.36, side * 0.16);
        c.quadraticCurveTo(-0.18, side * 0.12, 0.02, side * 0.04);
        c.closePath();
      },
      makeLinearGrad(ctx, 0.02, side * 0.06, -0.34, side * 0.20, dL, dM, dS),
      INK,
      0.058
    );
  }

  // Tapered acid-oozing abdomen tip
  shadedPoly(
    ctx,
    [[0.08, -0.14], [-0.26, -0.06], [-0.34, 0], [-0.26, 0.06], [0.08, 0.14]],
    dL, dM, dS, INK, 0.058
  );

  // Trailing acid droplet behind tail communicating toxic trail!
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.34, 0);
      c.quadraticCurveTo(-0.44, -0.11, -0.52, 0);
      c.quadraticCurveTo(-0.44, 0.11, -0.34, 0);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.50, -0.08, -0.34, 0.08, aL, aM, aS),
    INK,
    0.046
  );
  if (!flash) {
    poly(ctx, [[-0.45, -0.04], [-0.41, -0.05], [-0.41, -0.01]], '#f6ffd6', null, 0);
  }

  ctx.restore();
}

function drawSegment(ctx, x, y, halfH, idx, windup, flash) {
  const [cL, cM, cS] = flashRamp(flash, ...CHITIN);
  const [dL, dM, dS] = flashRamp(flash, ...CHITIN_DARK);

  ctx.save();
  ctx.translate(x, y);

  // Subtle paired lateral carapace spines
  for (const side of [-1, 1]) {
    shadedPoly(
      ctx,
      [
        [-0.08, side * (halfH - 0.04)],
        [-0.22, side * (halfH + 0.12)],
        [0.08, side * (halfH - 0.02)],
      ],
      dL, dM, dS, INK, 0.052
    );
  }

  // Overlapping curved crescent chitin tergite plate
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.28, -halfH * 0.72);
      c.quadraticCurveTo(0.06, -halfH * 1.12, 0.34, -halfH * 0.62);
      c.quadraticCurveTo(0.42, 0, 0.34, halfH * 0.62);
      c.quadraticCurveTo(0.06, halfH * 1.12, -0.28, halfH * 0.72);
      c.quadraticCurveTo(-0.20, 0, -0.28, -halfH * 0.72);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.24, -halfH, 0.34, halfH, cL, cM, cS),
    INK,
    0.072
  );

  if (!flash) {
    // Cool lower/back shadow crescent
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.24, halfH * 0.24);
        c.quadraticCurveTo(0.08, halfH * 0.68, 0.32, halfH * 0.34);
        c.quadraticCurveTo(0.28, halfH * 0.68, 0.02, halfH * 0.92);
        c.quadraticCurveTo(-0.18, halfH * 0.80, -0.24, halfH * 0.24);
        c.closePath();
      },
      'rgba(4, 18, 18, 0.38)',
      null,
      0
    );

    // Subtle dorsal ridge keel & top specular arc
    inkLine(ctx, [[-0.16, 0], [0.22, 0]], '#072a27', 0.044);
    inkLine(
      ctx,
      [[-0.18, -halfH * 0.68], [0.06, -halfH * 0.82], [0.24, -halfH * 0.56]],
      windup ? 'rgba(196, 255, 168, 0.50)' : 'rgba(154, 240, 212, 0.36)',
      0.036
    );
    // Faint armored plate rivet-tick
    if (idx === 0) {
      inkLine(ctx, [[0.10, -halfH * 0.42], [0.16, -halfH * 0.14]], INK_SOFT, 0.028);
      inkLine(ctx, [[0.10, halfH * 0.42], [0.16, halfH * 0.14]], INK_SOFT, 0.028);
    }
  }

  ctx.restore();
}

function drawAcidGland(ctx, gx, gy, windup, phase, flash) {
  const [dL, dM, dS] = flashRamp(flash, ...CHITIN_DARK);
  const [aL, aM, aS] = flashRamp(flash, ...(windup ? ACID_HOT : ACID));
  const swell = windup ? 1.16 : 1.0 + Math.sin(phase * 2) * 0.04;

  ctx.save();
  ctx.translate(gx, gy);
  ctx.scale(swell, swell);

  // Dark organic chitin cradle ring anchoring the sac into the carapace
  pathFillStroke(
    ctx,
    (c) => {
      c.ellipse(0, 0, 0.39, 0.27, 0, 0, Math.PI * 2);
    },
    makeLinearGrad(ctx, -0.36, -0.24, 0.36, 0.24, dL, dM, dS),
    INK,
    0.062
  );

  // Clamping chitin ribs cradling left & right edges of the sac
  if (!flash) {
    for (const side of [-1, 1]) {
      inkLine(ctx, [[-0.22, side * 0.24], [-0.12, side * 0.12]], '#072a27', 0.042);
      inkLine(ctx, [[0.18, side * 0.24], [0.10, side * 0.12]], '#072a27', 0.042);
    }
  }

  // Translucent bubbling acid reservoir
  pathFillStroke(
    ctx,
    (c) => {
      c.ellipse(0, 0, 0.31, 0.195, 0, 0, Math.PI * 2);
    },
    makeLinearGrad(ctx, -0.24, -0.18, 0.28, 0.18, aL, aM, aS),
    INK,
    0.052
  );

  if (!flash) {
    // 3 crisp internal bubbling orbs (zero blurry radial halos!)
    const drawBubble = (bx, by, br, fill) => {
      ctx.beginPath();
      ctx.arc(bx, by, br, 0, Math.PI * 2);
      ctx.fillStyle = fill;
      ctx.fill();
      ctx.strokeStyle = '#14592f';
      ctx.lineWidth = 0.024;
      ctx.stroke();
    };
    drawBubble(-0.11, -0.02, windup ? 0.088 : 0.074, windup ? '#f6ffd6' : '#d8ff88');
    drawBubble(0.08, 0.04, windup ? 0.076 : 0.062, '#9aff54');
    drawBubble(0.14, -0.06, 0.044, '#f0ffd0');

    // Top-left glossy specular streak
    inkLine(ctx, [[-0.20, -0.08], [-0.04, -0.13]], 'rgba(255, 255, 232, 0.72)', 0.036);
  }

  ctx.restore();
}

function drawHead(ctx, hx, hy, windup, phase, flash) {
  const [cL, cM, cS] = flashRamp(flash, ...CHITIN);
  const [bL, bM, bS] = flashRamp(flash, ...BONE);
  const [aL, aM] = flashRamp(flash, ...(windup ? ACID_HOT : ACID));

  ctx.save();
  ctx.translate(hx, hy);

  // 1. Curved sweeping chitin antennae (mirror Y so both point forward from head!)
  const antSway = windup ? -0.14 : Math.sin(phase) * 0.06;
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(1, side);
    ctx.beginPath();
    ctx.moveTo(0.28, 0.22);
    ctx.quadraticCurveTo(0.58, 0.42 + antSway, 0.86, 0.56 + antSway * 1.3);
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.082;
    ctx.stroke();
    ctx.strokeStyle = flash ? '#ffffff' : '#2ea686';
    ctx.lineWidth = 0.032;
    ctx.stroke();
    ctx.restore();
  }

  // 2. Fierce inward-curving serrated ivory pincers tipped with venom!
  const openAng = windup ? 0.36 : 0.04 + Math.abs(Math.sin(phase)) * 0.05;
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(1, side);
    ctx.translate(0.42, 0.16);
    ctx.rotate(openAng);
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.08, -0.04);
        c.quadraticCurveTo(0.22, 0.02, 0.44, 0.14);
        c.quadraticCurveTo(0.54, -0.02, 0.44, -0.16);
        c.quadraticCurveTo(0.32, -0.04, 0.20, 0.02);
        c.lineTo(0.12, -0.03);
        c.lineTo(0.06, 0.04);
        c.lineTo(-0.08, 0.09);
        c.closePath();
      },
      makeLinearGrad(ctx, -0.06, -0.08, 0.48, 0.14, bL, bM, bS),
      INK,
      0.052
    );
    // Venom-coated inner curved tip!
    if (!flash) {
      poly(ctx, [[0.34, -0.04], [0.46, -0.16], [0.45, 0.02]], aL, null, 0);
    }
    ctx.restore();
  }

  // Venom strand strung between open pincers during WINDUP!
  if (windup && !flash) {
    inkLine(ctx, [[0.78, -0.22], [0.84, 0], [0.78, 0.22]], aM, 0.034);
    inkLine(ctx, [[0.81, -0.11], [0.82, 0.11]], '#f0ffd0', 0.016);
  }

  // 3. Armored cephalic shield plate
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.18, -0.24);
      c.quadraticCurveTo(0.14, -0.44, 0.48, -0.24);
      c.quadraticCurveTo(0.58, 0, 0.48, 0.24);
      c.quadraticCurveTo(0.14, 0.44, -0.18, 0.24);
      c.quadraticCurveTo(-0.12, 0, -0.18, -0.24);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.16, -0.38, 0.52, 0.36, cL, cM, cS),
    INK,
    0.072
  );

  if (!flash) {
    // Center cranial suture + upper highlight bevel
    inkLine(ctx, [[-0.06, 0], [0.42, 0]], '#072a27', 0.036);
    inkLine(ctx, [[-0.04, -0.28], [0.24, -0.31], [0.40, -0.20]], 'rgba(164, 244, 218, 0.40)', 0.032);

    // 4. Recessed compound amber-acid eyes + secondary ocelli
    for (const side of [-1, 1]) {
      // Main compound eye socket
      ctx.beginPath();
      ctx.ellipse(0.32, side * 0.17, 0.09, 0.075, side * -0.25, 0, Math.PI * 2);
      ctx.fillStyle = '#0a1214';
      ctx.fill();
      ctx.beginPath();
      ctx.ellipse(0.34, side * 0.17, 0.056, 0.046, side * -0.25, 0, Math.PI * 2);
      ctx.fillStyle = windup ? '#ffe46b' : '#ffbe38';
      ctx.fill();
      ctx.beginPath();
      ctx.arc(0.35, side * 0.155, 0.02, 0, Math.PI * 2);
      ctx.fillStyle = '#fff8d4';
      ctx.fill();

      // Secondary tiny ocellus
      ctx.beginPath();
      ctx.arc(0.16, side * 0.23, 0.034, 0, Math.PI * 2);
      ctx.fillStyle = '#0a1214';
      ctx.fill();
      ctx.beginPath();
      ctx.arc(0.17, side * 0.23, 0.018, 0, Math.PI * 2);
      ctx.fillStyle = '#c8ff52';
      ctx.fill();
    }
  }

  ctx.restore();
}

function drawParts(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const windup = !dead && e.combatState === 'WINDUP';
  const phase = dead ? 0 : fc * 0.22;

  beginSkin(ctx, e);

  if (windup) {
    // Coiled tense strike readiness
    ctx.scale(0.94, 1.07);
  }

  // Segment positions with subtle sinuous centipede wave
  const segXs = [0.22, -0.18, -0.58, -0.96];
  const segHs = [0.40, 0.37, 0.33, 0.28];
  const segYs = segXs.map((_, i) => (dead ? 0 : Math.sin(phase - i * 0.95) * (windup ? 0.04 : 0.065)));

  // 1. 8 articulated tapered legs (underneath body segments)
  for (let i = 0; i < 4; i++) {
    drawLeg(ctx, segXs[i], segYs[i], i, -1, phase, windup, flash);
    drawLeg(ctx, segXs[i], segYs[i], i, 1, phase, windup, flash);
  }

  // 2. Caudal cerci + trailing acid droplet
  drawCaudalStinger(ctx, segYs[3], windup, flash);

  // 3. 4 overlapping curved chitin tergites (posterior -> anterior)
  for (let i = 3; i >= 0; i--) {
    drawSegment(ctx, segXs[i], segYs[i], segHs[i], i, windup, flash);
  }

  // 4. Integrated bubbling acid gland anchored across segments 2–3
  drawAcidGland(ctx, -0.62, (segYs[2] + segYs[3]) * 0.5, windup, phase, flash);

  // 5. Armored head, curved antennae & serrated venom-tipped mandibles
  drawHead(ctx, 0.44, segYs[0] * 0.85, windup, phase, flash);

  endSkin(ctx);
}

export const animationFrequency = 0.22;
export function draw(e) {
  drawParts(e);
}
export function drawBody(e) {
  drawParts(e);
}
export function drawLive() {}
