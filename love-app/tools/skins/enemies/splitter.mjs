/**
 * love-app/tools/skins/enemies/splitter.mjs
 * #10 — Parasita Divisor (SPLITTER) — Lote 3: Praga, Vermes & Parasitas
 * Neo-Arcane / Gothic Ink overhaul (top-down mitotic parasite facing +X, centered (0,0) pivot):
 * - Two organic rounded gelatinous-chitin brood lobes (zero flat blocky hexagons!) separated
 *   by a dark mitotic cleavage seam spanned by tense glowing viscous filaments
 * - Two translucent aquamarine-mint incubation chambers replacing the old "googly button eyes":
 *   each cradles a coiled segmented embryonic larva with tiny amber eye specks (previewing #11!)
 * - 4 articulated tapered femur+tibia legs with alternating stride (zero floating triangles!)
 * - Armored parasitic head shield, 4 recessed amber eyes, deep dark gullet, curved ivory fangs
 *   with cyan mucus tips & gelatinous tongue/stinger projecting on WINDUP
 * - Expressive WINDUP pose (lobes swell & pull slightly apart straining glowing mitotic strands,
 *   sacs bulge +12%, jaws wide open with stinger extended)
 *
 * Envelope guardrail: baseRadius=15, MOB_CELL=160, prefScale=2.5333, maxHalf=72 px (1.894 u).
 * All pixels across all 7 frames stay inside [-1.60..+1.60] x [-1.40..+1.40] so
 * scaleFactor=2.5333 stays locked uniformly.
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

const BODY = ['#29d6c1', '#0d7b80', '#062c36'];
const BODY_DARK = ['#128287', '#084752', '#041d24'];
const LEG = ['#14757c', '#08404a', '#041b22'];
const SAC = ['#a8ffea', '#42e0c8', '#117572'];
const SAC_HOT = ['#d6fff4', '#6ef5df', '#17948c'];
const BONE = [BONE_LIGHT, BONE_MID, BONE_DARK];

function drawLeg(ctx, side, pair, phase, windup, flash) {
  const [lL, lM, lS] = flashRamp(flash, ...LEG);
  const p = phase + pair * Math.PI * 0.92 + (side < 0 ? Math.PI : 0);
  const sweep = windup ? (pair === 0 ? -0.10 : 0.08) : Math.cos(p) * 0.14;
  const lift = windup ? 0 : Math.max(0, Math.sin(p)) * 0.08;

  const isRear = pair === 0;
  const hipX = isRear ? -0.68 : 0.04;
  const hipY = side * 0.56;
  const kneeX = hipX + (isRear ? -0.22 : 0.10) + sweep * 0.5;
  const kneeY = side * (0.94 - lift * 0.5);
  const tipX = hipX + (isRear ? -0.34 : 0.22) + sweep;
  const tipY = side * (1.20 - lift);

  const dx = tipX - kneeX;
  const dy = tipY - kneeY;
  const kAng = Math.atan2(dy, dx);
  const knx = -Math.sin(kAng);
  const kny = Math.cos(kAng);
  const wK = 0.082;
  // Ensure normal (nx, ny) points roughly toward +X so hip-left -> knee-left never twists!
  const flipN = knx < 0 ? -1 : 1;
  const nx = knx * flipN;
  const ny = kny * flipN;

  ctx.save();
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(hipX - 0.12, hipY - side * 0.05);
      c.lineTo(kneeX - nx * wK, kneeY - ny * wK);
      c.lineTo(tipX, tipY);
      c.lineTo(kneeX + nx * wK, kneeY + ny * wK);
      c.lineTo(hipX + 0.12, hipY - side * 0.05);
      c.closePath();
    },
    makeLinearGrad(ctx, hipX, hipY, tipX, tipY, lL, lM, lS),
    INK,
    0.064
  );

  if (!flash) {
    inkLine(ctx, [[hipX, hipY + side * 0.06], [kneeX, kneeY - side * 0.04]], 'rgba(130, 244, 224, 0.30)', 0.026);
  }
  ctx.restore();
}

function drawMitoticSeam(ctx, sep, windup, phase, flash) {
  // Dark abyssal fissure between the two brood lobes
  const seamH = 0.14 + sep * 1.45;
  poly(
    ctx,
    [[-1.08, -seamH], [0.28, -seamH], [0.34, 0], [0.28, seamH], [-1.08, seamH], [-1.14, 0]],
    flash ? '#d8ecff' : '#07161e',
    null,
    0
  );

  if (flash) return;

  // Strained viscous bioluminescent filaments bridging the cleavage seam!
  const strandCol = windup ? '#c4fff2' : '#7bf5df';
  const pulse = Math.sin(phase * 2) * 0.03;
  const xs = [-0.88, -0.52, -0.14, 0.14];
  for (let i = 0; i < xs.length; i++) {
    const sx = xs[i];
    const pinch = (i % 2 === 0 ? 1 : -1) * (0.04 + pulse);
    inkLine(ctx, [[sx, -seamH - 0.02], [sx + pinch, 0], [sx, seamH + 0.02]], strandCol, windup ? 0.046 : 0.032);
    if (windup) {
      inkLine(ctx, [[sx + pinch * 0.5, -seamH * 0.45], [sx + pinch, 0], [sx + pinch * 0.5, seamH * 0.45]], '#ffffff', 0.016);
    }
  }
}

function drawBroodLobe(ctx, side, sep, pulse, windup, flash) {
  const [bL, bM, bS] = flashRamp(flash, ...BODY);
  const [dL, dM, dS] = flashRamp(flash, ...BODY_DARK);
  const [sL, sM, sS] = flashRamp(flash, ...(windup ? SAC_HOT : SAC));

  ctx.save();
  ctx.translate(-0.34, side * sep);
  ctx.scale(1, side);

  const swell = (windup ? 1.07 : 1.0) + pulse * 0.025;

  // 1. Organic rounded gelatinous-chitin brood chamber
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.74, 0.07);
      c.quadraticCurveTo(-0.88, 0.36 * swell, -0.54, 0.72 * swell);
      c.quadraticCurveTo(-0.08, 0.88 * swell, 0.38, 0.64 * swell);
      c.quadraticCurveTo(0.72, 0.42 * swell, 0.68, 0.07);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.68, 0.10, 0.56, 0.76, bL, bM, bS),
    INK,
    0.07
  );

  if (!flash) {
    // Cool outer/rear chitin shading plane
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.72, 0.34 * swell);
        c.quadraticCurveTo(-0.50, 0.68 * swell, -0.06, 0.78 * swell);
        c.quadraticCurveTo(0.32, 0.72 * swell, 0.58, 0.38 * swell);
        c.quadraticCurveTo(0.24, 0.56 * swell, -0.14, 0.54 * swell);
        c.quadraticCurveTo(-0.50, 0.50 * swell, -0.72, 0.34 * swell);
        c.closePath();
      },
      'rgba(4, 24, 32, 0.40)',
      null,
      0
    );

    // Subtle chitin flank fold & dorsal damp highlight
    inkLine(ctx, [[-0.56, 0.16], [-0.14, 0.14], [0.34, 0.16]], 'rgba(196, 255, 240, 0.40)', 0.032);
    inkLine(ctx, [[0.18, 0.58 * swell], [0.46, 0.40 * swell]], INK_SOFT, 0.03);
  }

  // 2. Dark organic rim cradling the translucent incubation chamber
  const sacSc = windup ? 1.12 : 1.0;
  ctx.save();
  ctx.translate(-0.08, 0.40 * swell);
  ctx.scale(sacSc, sacSc);

  pathFillStroke(
    ctx,
    (c) => {
      c.ellipse(0, 0, 0.34, 0.24, -0.08, 0, Math.PI * 2);
    },
    makeLinearGrad(ctx, -0.32, -0.22, 0.32, 0.22, dL, dM, dS),
    INK,
    0.052
  );

  // Translucent aquamarine-mint egg sac membrane
  pathFillStroke(
    ctx,
    (c) => {
      c.ellipse(0, 0, 0.275, 0.185, -0.08, 0, Math.PI * 2);
    },
    makeLinearGrad(ctx, -0.22, -0.16, 0.24, 0.18, sL, sM, sS),
    INK,
    0.044
  );

  if (!flash) {
    // Coiled embryonic larva curled inside (previews #11 SPLITTER_MINI — zero button eyes!)
    ctx.beginPath();
    ctx.moveTo(-0.15, 0.02);
    ctx.quadraticCurveTo(-0.04, -0.12, 0.12, -0.04);
    ctx.quadraticCurveTo(0.18, 0.08, 0.03, 0.10);
    ctx.quadraticCurveTo(-0.07, 0.09, -0.10, 0.02);
    ctx.strokeStyle = '#07333d';
    ctx.lineWidth = 0.095;
    ctx.stroke();
    ctx.strokeStyle = '#158f88';
    ctx.lineWidth = 0.052;
    ctx.stroke();

    // Tiny segmented ring notches on embryonic larva
    inkLine(ctx, [[-0.02, -0.09], [0.0, -0.03]], '#06262e', 0.02);
    inkLine(ctx, [[0.09, -0.02], [0.05, 0.03]], '#06262e', 0.02);

    // Tiny amber speck eye on the curled larva head
    ctx.beginPath();
    ctx.arc(0.10, -0.02, 0.024, 0, Math.PI * 2);
    ctx.fillStyle = windup ? '#ffe56e' : '#ffbf3b';
    ctx.fill();

    // Curved glassy specular highlight across upper sac dome
    inkLine(ctx, [[-0.18, -0.08], [-0.02, -0.13]], 'rgba(255, 255, 255, 0.72)', 0.03);
  }

  ctx.restore();
  ctx.restore();
}

function drawHead(ctx, windup, phase, flash) {
  const [bL, bM, bS] = flashRamp(flash, ...BODY);
  const [bEL, bEM, bES] = flashRamp(flash, ...BONE);
  const [sL] = flashRamp(flash, ...(windup ? SAC_HOT : SAC));
  const gape = windup ? 0.13 : Math.abs(Math.sin(phase)) * 0.03;

  ctx.save();
  ctx.translate(0.56, 0);

  // 1. Deep dark gullet behind fangs
  pathFillStroke(
    ctx,
    (c) => {
      c.ellipse(0.32, 0, 0.24 + gape * 0.3, 0.24 + gape * 0.85, 0, 0, Math.PI * 2);
    },
    flash ? '#d8ecff' : '#0b1620',
    INK,
    0.052
  );

  // 2. Gelatinous venom tongue / stinger extending on WINDUP!
  if (windup) {
    shadedPoly(
      ctx,
      [[0.24, -0.07], [0.76, 0], [0.24, 0.07]],
      sL, '#2fd6b8', '#0e6b66', INK, 0.044
    );
  }

  // 3. Curved ivory fangs with cyan mucus tips
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(1, side);
    ctx.translate(0.28, 0.18 + gape * 0.75);
    ctx.rotate(windup ? -0.16 : 0.06);
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.06, -0.08);
        c.quadraticCurveTo(0.20, -0.02, 0.38, -0.18);
        c.quadraticCurveTo(0.22, 0.14, -0.04, 0.10);
        c.closePath();
      },
      makeLinearGrad(ctx, -0.04, 0.08, 0.36, -0.16, bES, bEM, bEL),
      INK,
      0.048
    );
    if (!flash) {
      poly(ctx, [[0.24, -0.06], [0.37, -0.18], [0.28, 0.0]], '#7efae2', null, 0);
    }
    ctx.restore();
  }

  // 4. Organic armored parasitic head carapace
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.24, -0.32);
      c.quadraticCurveTo(0.06, -0.50, 0.42, -0.30);
      c.quadraticCurveTo(0.40, 0, 0.42, 0.30);
      c.quadraticCurveTo(0.06, 0.50, -0.24, 0.32);
      c.quadraticCurveTo(-0.18, 0, -0.24, -0.32);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.22, -0.44, 0.42, 0.44, bL, bM, bS),
    INK,
    0.072
  );

  if (!flash) {
    // Center cranial cleavage groove matching body seam
    inkLine(ctx, [[-0.14, 0], [0.28, 0]], '#06242c', 0.042);
    inkLine(ctx, [[-0.08, -0.32], [0.16, -0.36], [0.30, -0.24]], 'rgba(204, 255, 244, 0.44)', 0.032);

    // 4 recessed amber bioluminescent eyes (2 main + 2 secondary)
    for (const side of [-1, 1]) {
      // Main eye
      ctx.beginPath();
      ctx.ellipse(0.24, side * 0.21, 0.08, 0.065, side * -0.25, 0, Math.PI * 2);
      ctx.fillStyle = '#09161c';
      ctx.fill();
      ctx.beginPath();
      ctx.ellipse(0.26, side * 0.21, 0.048, 0.04, side * -0.25, 0, Math.PI * 2);
      ctx.fillStyle = windup ? '#ffe56e' : '#ffbf3b';
      ctx.fill();
      ctx.beginPath();
      ctx.arc(0.27, side * 0.195, 0.017, 0, Math.PI * 2);
      ctx.fillStyle = '#fff8d4';
      ctx.fill();

      // Secondary rear eye
      ctx.beginPath();
      ctx.arc(0.06, side * 0.26, 0.036, 0, Math.PI * 2);
      ctx.fillStyle = '#09161c';
      ctx.fill();
      ctx.beginPath();
      ctx.arc(0.07, side * 0.26, 0.02, 0, Math.PI * 2);
      ctx.fillStyle = '#7bfae2';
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
  const windup = !dead && (e.combatState === 'WINDUP' || e.leapState === 'windup');
  const phase = dead ? 0 : fc * 0.18;
  const pulse = dead ? 0 : Math.sin(phase);
  const sep = dead ? e.deathPose * 0.36 : windup ? 0.085 : 0.02 + Math.max(0, pulse) * 0.022;

  beginSkin(ctx, e);

  // 1. 4 articulated tapered legs beneath the brood lobes
  for (const side of [-1, 1]) {
    drawLeg(ctx, side, 0, phase, windup, flash);
    drawLeg(ctx, side, 1, phase, windup, flash);
  }

  // 2. Dark mitotic cleavage seam with strained bioluminescent filaments
  drawMitoticSeam(ctx, sep, windup, phase, flash);

  // 3. Bilateral organic brood lobes containing coiled embryonic larvae
  drawBroodLobe(ctx, -1, sep, pulse, windup, flash);
  drawBroodLobe(ctx, 1, sep, -pulse, windup, flash);

  // 4. Armored parasitic head, 4 amber eyes, curved fangs & WINDUP stinger
  drawHead(ctx, windup, phase, flash);

  endSkin(ctx);
}

export const animationFrequency = 0.18;
export function draw(e) {
  drawParts(e);
}
export function drawBody(e) {
  drawParts(e);
}
export function drawLive() {}
