/**
 * love-app/tools/skins/enemies/cryptWeaver.mjs
 * #12 — Tecelã das Catacumbas (CRYPT_WEAVER) — Lote 3: Praga, Vermes & Parasitas
 * Neo-Arcane / Gothic Ink overhaul (top-down catacomb spider facing +X, centered (0,0) pivot):
 * - 8 articulated radially fanned spider legs (femur + sharp tapered tarsus with subtle
 *   knee highlight bands — zero uniform-width square-ended straws, zero crossing clutter!)
 * - Bulbous obsidian-slate abdomen with rear spinnerets trailing a delicate silver silk thread
 *   and a Gothic hourglass/skull funerary marking replacing the old plain ">" chevron
 * - Armored ash-slate cephalothorax with cluster of 6 recessed crimson eyes (2 main + 4 outer),
 *   articulated pedipalps & curved ivory chelicerae fangs
 * - Expressive WINDUP pose (fixes legacy webTimer baker bug!): contracted posture, raised
 *   threatened front legs, wide-open fangs spinning a taut silver-gray silk orb between them!
 *
 * Envelope guardrail: baseRadius=14, MOB_CELL=160, prefScale=2.7143, maxHalf=72 px (1.894 u).
 * All pixels across all 7 frames stay inside [-1.60..+1.60] x [-1.46..+1.46] so
 * scaleFactor=2.7143 stays locked uniformly.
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

const CARAPACE = ['#a6b3c4', '#5c6678', '#252a38'];
const ABDOMEN = ['#575f73', '#2e3345', '#131621'];
const LEG = ['#687287', '#353a4d', '#151824'];
const SILK = ['#eef2f7', '#c5ced9', '#7d8899'];
const BONE = [BONE_LIGHT, BONE_MID, BONE_DARK];

function drawTaperedSeg(ctx, x1, y1, x2, y2, r1, r2, lCol, mCol, sCol, outlineW) {
  const dx = x2 - x1;
  const dy = y2 - y1;
  const len = Math.hypot(dx, dy) || 0.001;
  const nx = -dy / len;
  const ny = dx / len;
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(x1 + nx * r1, y1 + ny * r1);
      c.lineTo(x2 + nx * r2, y2 + ny * r2);
      c.lineTo(x2 - nx * r2, y2 - ny * r2);
      c.lineTo(x1 - nx * r1, y1 - ny * r1);
      c.closePath();
    },
    makeLinearGrad(ctx, x1, y1, x2, y2, lCol, mCol, sCol),
    INK,
    outlineW
  );
}

// Radial resting anchors for 4 spider leg pairs (y > 0 mirrored per side)
const LEG_REST = [
  { hx: 0.36, hy: 0.16, kx: 0.72, ky: 0.62, tx: 1.06, ty: 0.96 }, // Pair 0: front
  { hx: 0.22, hy: 0.22, kx: 0.42, ky: 0.78, tx: 0.56, ty: 1.24 }, // Pair 1: mid-front
  { hx: 0.06, hy: 0.22, kx: -0.14, ky: 0.78, tx: -0.32, ty: 1.24 }, // Pair 2: mid-rear
  { hx: -0.10, hy: 0.18, kx: -0.58, ky: 0.66, tx: -1.04, ty: 1.00 }, // Pair 3: rear
];

function drawSpiderLeg(ctx, pair, side, phase, windup, flash) {
  const [lL, lM, lS] = flashRamp(flash, ...LEG);
  const spec = LEG_REST[pair];
  const p = phase + pair * 1.55 + (side < 0 ? Math.PI : 0);
  const sweep = windup ? 0 : Math.cos(p) * 0.11;
  const lift = windup ? 0 : Math.max(0, Math.sin(p)) * 0.08;

  let kx = spec.kx + sweep * 0.45;
  let ky = spec.ky - lift * 0.45;
  let tx = spec.tx + sweep;
  let ty = spec.ty - lift;

  // On WINDUP, raise & spread the front pair framing the silk orb!
  if (windup && pair === 0) {
    kx = 0.86;
    ky = 0.56;
    tx = 1.24;
    ty = 0.72;
  }

  ctx.save();
  ctx.scale(1, side);

  // Outer femur (robust)
  drawTaperedSeg(ctx, spec.hx, spec.hy, kx, ky, 0.088, 0.068, lL, lM, lS, 0.056);
  // Tapered sharp tarsus (points cleanly into claw tip)
  drawTaperedSeg(ctx, kx, ky, tx, ty, 0.064, 0.012, lM, lS, '#0e111a', 0.05);

  if (!flash) {
    // Crisp knee joint cap & subtle ash-slate highlight band
    ctx.beginPath();
    ctx.arc(kx, ky, 0.052, 0, Math.PI * 2);
    ctx.fillStyle = '#8b97aa';
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.032;
    ctx.stroke();

    // Fine femur highlight streak
    inkLine(ctx, [[spec.hx + (kx - spec.hx) * 0.2, spec.hy + (ky - spec.hy) * 0.2], [kx, ky]], 'rgba(204, 218, 236, 0.34)', 0.022);
  }

  ctx.restore();
}

function drawSpinneretsAndSilk(ctx, tailX, phase, windup, flash) {
  const [aL, aM, aS] = flashRamp(flash, ...ABDOMEN);
  const [sL, sM] = flashRamp(flash, ...SILK);

  // Delicate trailing silver silk thread behind spinnerets
  if (!flash) {
    const sway = windup ? 0.05 : Math.sin(phase) * 0.08;
    inkLine(
      ctx,
      [[tailX - 0.06, 0], [tailX - 0.24, sway], [tailX - 0.42, -sway * 0.6]],
      sM,
      0.032
    );
    inkLine(
      ctx,
      [[tailX - 0.08, 0], [tailX - 0.24, sway]],
      sL,
      0.015
    );
  }

  // Twin short rear spinneret cones
  for (const side of [-1, 1]) {
    shadedPoly(
      ctx,
      [
        [tailX + 0.08, side * 0.14],
        [tailX - 0.16, side * 0.10],
        [tailX + 0.08, side * 0.02],
      ],
      aM, aS, '#0e1018', INK, 0.048
    );
  }
}

function drawAbdomen(ctx, windup, phase, flash) {
  const [aL, aM, aS] = flashRamp(flash, ...ABDOMEN);
  const [sL, sM] = flashRamp(flash, ...SILK);
  const breathe = windup ? 0.96 : 1.0 + Math.sin(phase * 1.5) * 0.025;

  ctx.save();
  ctx.translate(-0.56, 0);
  ctx.scale(breathe, windup ? 1.06 : 1 / Math.sqrt(breathe));

  // Bulbous rounded obsidian-slate abdomen
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.56, 0);
      c.quadraticCurveTo(-0.52, -0.52, -0.02, -0.54);
      c.quadraticCurveTo(0.46, -0.52, 0.56, 0);
      c.quadraticCurveTo(0.46, 0.52, -0.02, 0.54);
      c.quadraticCurveTo(-0.52, 0.52, -0.56, 0);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.44, -0.48, 0.48, 0.50, aL, aM, aS),
    INK,
    0.072
  );

  if (!flash) {
    // Cool lower/rear shadow crescent
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.48, 0.14);
        c.quadraticCurveTo(-0.18, 0.48, 0.34, 0.32);
        c.quadraticCurveTo(0.18, 0.54, -0.18, 0.50);
        c.quadraticCurveTo(-0.42, 0.42, -0.48, 0.14);
        c.closePath();
      },
      'rgba(10, 12, 20, 0.44)',
      null,
      0
    );

    // Top-left glossy carapace highlight arc
    inkLine(ctx, [[-0.36, -0.32], [0.02, -0.42], [0.32, -0.28]], 'rgba(186, 200, 222, 0.36)', 0.036);

    // Gothic pale-silk funerary hourglass / skull marking (evolves old ">" chevron!)
    // Rear inverted triangle
    poly(
      ctx,
      [[-0.28, -0.20], [0.0, 0], [-0.28, 0.20], [-0.18, 0]],
      sL,
      INK,
      0.03
    );
    // Front diamond crown
    poly(
      ctx,
      [[0.02, 0], [0.20, -0.18], [0.34, 0], [0.20, 0.18]],
      sM,
      INK,
      0.028
    );
    // Tiny eye-dots turning the marking into an eerie catacomb skull motif
    poly(ctx, [[0.14, -0.07], [0.21, -0.09], [0.20, -0.02]], '#1e2230', null, 0);
    poly(ctx, [[0.14, 0.07], [0.21, 0.09], [0.20, 0.02]], '#1e2230', null, 0);
  }

  ctx.restore();
}

function drawCephalothorax(ctx, windup, phase, flash) {
  const [cL, cM, cS] = flashRamp(flash, ...CARAPACE);
  const [bL, bM, bS] = flashRamp(flash, ...BONE);
  const [sL, sM, sS] = flashRamp(flash, ...SILK);

  ctx.save();
  ctx.translate(0.32, 0);

  // 1. Short articulated pedipalps flanking the chelicerae
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(1, side);
    drawTaperedSeg(ctx, 0.22, 0.20, 0.56, windup ? 0.34 : 0.26, 0.068, 0.032, cL, cM, cS, 0.048);
    ctx.restore();
  }

  // 2. Curved ivory chelicerae fangs
  const fangOpen = windup ? -0.26 : Math.sin(phase) * 0.04;
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(1, side);
    ctx.translate(0.36, 0.11 + (windup ? 0.08 : 0));
    ctx.rotate(fangOpen);
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.04, -0.06);
        c.quadraticCurveTo(0.24, -0.02, 0.44, -0.18);
        c.quadraticCurveTo(0.26, 0.12, -0.04, 0.09);
        c.closePath();
      },
      makeLinearGrad(ctx, -0.02, 0.08, 0.42, -0.16, bS, bM, bL),
      INK,
      0.048
    );
    ctx.restore();
  }

  // 3. Armored ash-slate cephalothorax carapace
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.34, -0.20);
      c.quadraticCurveTo(-0.02, -0.44, 0.38, -0.26);
      c.quadraticCurveTo(0.50, 0, 0.38, 0.26);
      c.quadraticCurveTo(-0.02, 0.44, -0.34, 0.20);
      c.quadraticCurveTo(-0.28, 0, -0.34, -0.20);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.30, -0.38, 0.46, 0.38, cL, cM, cS),
    INK,
    0.072
  );

  if (!flash) {
    // Center dorsal armor groove & crisp specular edge
    inkLine(ctx, [[-0.22, 0], [0.24, 0]], INK_SOFT, 0.036);
    inkLine(ctx, [[-0.16, -0.26], [0.14, -0.30], [0.30, -0.18]], 'rgba(232, 240, 250, 0.46)', 0.03);

    // 4. Cluster of 6 recessed crimson spider eyes (2 main + 4 secondary)
    const irisCol = windup ? '#ff4a68' : '#ff264c';
    const eyes = [
      // Main forward-facing pair
      [0.26, -0.12, 0.068, 0.056],
      [0.26, 0.12, 0.068, 0.056],
      // Upper-outer pair
      [0.14, -0.22, 0.046, 0.04],
      [0.14, 0.22, 0.046, 0.04],
      // Small inner-rear pair
      [0.06, -0.11, 0.034, 0.03],
      [0.06, 0.11, 0.034, 0.03],
    ];
    for (const [ex, ey, rx, ry] of eyes) {
      ctx.beginPath();
      ctx.ellipse(ex, ey, rx * 1.25, ry * 1.25, 0, 0, Math.PI * 2);
      ctx.fillStyle = '#0c0f18';
      ctx.fill();
      ctx.beginPath();
      ctx.ellipse(ex + 0.01, ey, rx * 0.8, ry * 0.78, 0, 0, Math.PI * 2);
      ctx.fillStyle = irisCol;
      ctx.fill();
      ctx.beginPath();
      ctx.arc(ex + 0.02, ey - ry * 0.22, Math.max(0.012, rx * 0.26), 0, Math.PI * 2);
      ctx.fillStyle = '#ffd6de';
      ctx.fill();
    }
  }

  // 5. WINDUP: taut silver-gray silk orb spun between the open chelicerae!
  if (windup) {
    const ox = 0.78;
    const or = 0.23;
    // Silk anchor strands from fangs to orb
    if (!flash) {
      inkLine(ctx, [[0.56, -0.24], [ox, -or * 0.7]], sL, 0.028);
      inkLine(ctx, [[0.56, 0.24], [ox, or * 0.7]], sL, 0.028);
    }
    pathFillStroke(
      ctx,
      (c) => {
        c.arc(ox, 0, or, 0, Math.PI * 2);
      },
      makeLinearGrad(ctx, ox - or, -or, ox + or, or, sL, sM, sS),
      INK,
      0.056
    );
    if (!flash) {
      // Crossed web-mesh lines inside orb
      inkLine(ctx, [[ox - or * 0.72, -or * 0.35], [ox + or * 0.72, or * 0.35]], '#5e6878', 0.026);
      inkLine(ctx, [[ox - or * 0.35, or * 0.72], [ox + or * 0.45, -or * 0.65]], '#5e6878', 0.024);
      ctx.beginPath();
      ctx.arc(ox - 0.07, -0.07, 0.055, 0, Math.PI * 2);
      ctx.fillStyle = '#ffffff';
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
  const windup = !dead && (e.combatState === 'WINDUP' || (e.webTimer || 0) > 85);
  const phase = dead ? 0 : fc * 0.22;

  beginSkin(ctx, e);

  if (windup) {
    ctx.scale(0.95, 1.04);
    ctx.translate(-0.08, 0);
  }

  // 1. 8 radially fanned articulated spider legs
  for (let i = 0; i < 4; i++) {
    drawSpiderLeg(ctx, i, -1, phase, windup, flash);
    drawSpiderLeg(ctx, i, 1, phase, windup, flash);
  }

  // 2. Rear spinnerets & silver silk trail
  drawSpinneretsAndSilk(ctx, -1.10, phase, windup, flash);

  // 3. Bulbous obsidian-slate abdomen with Gothic funerary marking
  drawAbdomen(ctx, windup, phase, flash);

  // 4. Armored cephalothorax, 6 crimson eyes, pedipalps, fangs & WINDUP silk orb
  drawCephalothorax(ctx, windup, phase, flash);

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
