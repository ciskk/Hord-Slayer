/**
 * love-app/tools/skins/minibosses/broodMatriarch.mjs
 * #14 — Matriarca Parasita (BROOD_MATRIARCH) — MINIBOSS (Lote 3 Finale: Praga, Vermes & Parasitas)
 * Neo-Arcane / Gothic Ink overhaul (top-down parasite queen facing +X, centered (0,0) pivot):
 * - Supreme matriarch linking #10 SPLITTER & #11 SPLITTER_MINI into one cohesive lineage
 * - 6 radially fanned armored insectoid legs (normal-oriented drawTaperedSeg + knee caps,
 *   zero twists, zero crossing clutter!)
 * - Huge bulbous translucent brood abdomen cradling 3 oversized egg chambers, each showing
 *   a coiled segmented embryonic larva with amber eye speck (cyan-mint normal/WINDUP,
 *   blazing crimson ENRAGED, dimmed empty RECOVERY — replaces plain ">" button ovals!)
 * - Layered overlapping chitin thorax plates with dorsal crest spikes & inter-plate seams
 *   that glow cyan on WINDUP or crimson on ENRAGED
 * - Crowned queen head with 4 recessed eyes & massive curved serrated ivory mandibles
 *   (replaces blocky wrench-shaped C-clamps!)
 * - All 7 combat poses truly distinct (fixes legacy currentSkill baker bug!)
 *
 * Envelope guardrail: baseRadius=25, MB_CELL=256, prefScale=2.32, maxHalf=120 px (2.069 u).
 * All pixels across all 7 poses stay inside [-1.92..+1.92] x [-1.56..+1.56] so
 * scaleFactor=2.32 stays locked uniformly across every frame.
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

const CHITIN = ['#1ec4b0', '#0a636b', '#04252e'];
const CHITIN_DARK = ['#107a7f', '#073c47', '#031820'];
const CHITIN_REC = ['#167872', '#084047', '#031820'];
const CHITIN_REC_DARK = ['#0d5254', '#052930', '#021218'];
const LEG = ['#168287', '#08424c', '#031b22'];
const BONE = [BONE_LIGHT, BONE_MID, BONE_DARK];

function getPalettes(opts) {
  const { enraged, windup, recovery, flash } = opts;
  const body = flashRamp(flash, ...(recovery ? CHITIN_REC : CHITIN));
  const dark = flashRamp(flash, ...(recovery ? CHITIN_REC_DARK : CHITIN_DARK));
  const leg = flashRamp(flash, ...LEG);
  const bone = flashRamp(flash, ...BONE);

  let egg;
  if (flash) {
    egg = { sac: ['#ffffff', '#eef6ff', '#c8e5ff'], larva: '#c8e5ff', eye: '#ffffff', seam: '#ffffff', seamCore: '#ffffff' };
  } else if (recovery) {
    egg = { sac: ['#3c7d78', '#1d4d4c', '#0b2629'], larva: '#0f2b30', eye: '#6e5c3c', seam: '#072226', seamCore: null };
  } else if (enraged) {
    egg = { sac: ['#ffd6de', '#ff3658', '#750c22'], larva: '#5c0c1e', eye: '#ffe899', seam: '#ff2e50', seamCore: '#ffdce2' };
  } else if (windup) {
    egg = { sac: ['#dbfff6', '#72fae0', '#16968c'], larva: '#0d595c', eye: '#ffe675', seam: '#5ef7da', seamCore: '#f0fffc' };
  } else {
    egg = { sac: ['#a8ffea', '#3de0c4', '#0e706e'], larva: '#0b5257', eye: '#ffbf3b', seam: '#06262e', seamCore: null };
  }

  return { body, dark, leg, bone, egg };
}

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

// 3 spacious armored leg pairs anchored radially on thorax/abdomen (y > 0 mirrored)
const LEG_REST = [
  { hx: 0.30, hy: 0.28, kx: 0.62, ky: 0.80, tx: 0.86, ty: 1.22 }, // Pair 0: front
  { hx: -0.14, hy: 0.36, kx: -0.08, ky: 0.94, tx: 0.02, ty: 1.38 }, // Pair 1: mid
  { hx: -0.60, hy: 0.42, kx: -0.82, ky: 0.90, tx: -0.94, ty: 1.26 }, // Pair 2: rear
];

function drawQueenLeg(ctx, pair, side, phase, opts, pal) {
  const { windup, strike, recovery, flash } = opts;
  const [lL, lM, lS] = pal.leg;
  const spec = LEG_REST[pair];
  const p = phase + pair * 2.0 + (side < 0 ? Math.PI : 0);
  const sweep = recovery || windup || strike ? 0 : Math.cos(p) * 0.14;
  const lift = recovery || windup || strike ? 0 : Math.max(0, Math.sin(p)) * 0.08;

  let kx = spec.kx + sweep * 0.45;
  let ky = spec.ky - lift * 0.4;
  let tx = spec.tx + sweep;
  let ty = spec.ty - lift;

  if (pair === 0 && (windup || strike)) {
    kx = strike ? 0.80 : 0.72;
    ky = strike ? 0.72 : 0.76;
    tx = strike ? 1.12 : 1.00;
    ty = strike ? 1.02 : 1.12;
  } else if (recovery) {
    ky *= 0.9;
    ty *= 0.88;
  }

  ctx.save();
  ctx.scale(1, side);

  // Robust armored femur + sharp tapered claw tarsus
  drawTaperedSeg(ctx, spec.hx, spec.hy, kx, ky, 0.115, 0.085, lL, lM, lS, 0.056);
  drawTaperedSeg(ctx, kx, ky, tx, ty, 0.08, 0.015, lM, lS, '#021218', 0.052);

  if (!flash) {
    // Knee armor cap
    ctx.beginPath();
    ctx.arc(kx, ky, 0.068, 0, Math.PI * 2);
    ctx.fillStyle = opts.enraged ? '#8c3244' : '#2ea39c';
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.036;
    ctx.stroke();

    // Small lateral femur spur anchored strictly to animated (kx, ky)
    const fx = spec.hx + (kx - spec.hx) * 0.56;
    const fy = spec.hy + (ky - spec.hy) * 0.56;
    shadedPoly(
      ctx,
      [[spec.hx + (kx - spec.hx) * 0.42, spec.hy + (ky - spec.hy) * 0.42],
       [fx - 0.14, fy + 0.08],
       [spec.hx + (kx - spec.hx) * 0.72, spec.hy + (ky - spec.hy) * 0.72]],
      lL, lM, lS, INK, 0.032
    );
  }
  ctx.restore();
}

function drawEggChamber(ctx, cx, cy, rx, ry, rot, pal, opts) {
  const { flash, recovery } = opts;
  ctx.save();
  ctx.translate(cx, cy);
  ctx.rotate(rot);

  // Translucent egg sac dome
  pathFillStroke(
    ctx,
    (c) => {
      c.ellipse(0, 0, rx, ry, 0, 0, Math.PI * 2);
    },
    makeLinearGrad(ctx, -rx * 0.6, -ry * 0.7, rx * 0.7, ry * 0.7, pal.egg.sac[0], pal.egg.sac[1], pal.egg.sac[2]),
    INK,
    0.044
  );

  if (!flash) {
    // Coiled embryonic larva curled inside (matching #10 SPLITTER & #11 SPLITTER_MINI!)
    ctx.beginPath();
    ctx.moveTo(-rx * 0.48, ry * 0.08);
    ctx.quadraticCurveTo(-rx * 0.10, -ry * 0.48, rx * 0.40, -ry * 0.10);
    ctx.quadraticCurveTo(rx * 0.52, ry * 0.34, rx * 0.04, ry * 0.42);
    ctx.quadraticCurveTo(-rx * 0.28, ry * 0.36, -rx * 0.34, ry * 0.08);
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.085;
    ctx.stroke();
    ctx.strokeStyle = pal.egg.larva;
    ctx.lineWidth = 0.046;
    ctx.stroke();

    // Subtle embryonic segment crease
    inkLine(ctx, [[-0.02, -ry * 0.34], [0.02, -ry * 0.10]], '#051a20', 0.02);

    // Tiny amber/gold eye speck inside larva
    if (!recovery) {
      ctx.beginPath();
      ctx.arc(rx * 0.32, -ry * 0.04, 0.032, 0, Math.PI * 2);
      ctx.fillStyle = pal.egg.eye;
      ctx.fill();
    }

    // Glassy upper specular reflection streak
    inkLine(ctx, [[-rx * 0.52, -ry * 0.36], [-rx * 0.08, -ry * 0.56]], 'rgba(255, 255, 255, 0.74)', 0.03);
  }

  ctx.restore();
}

function drawAbdomen(ctx, pal, opts, phase) {
  const { flash, windup, enraged, recovery } = opts;
  const [bL, bM, bS] = pal.body;
  const [dL, dM, dS] = pal.dark;
  const swell = windup ? 1.09 : enraged ? 1.05 : recovery ? 0.94 : 1.0 + Math.sin(phase * 1.4) * 0.022;

  ctx.save();
  ctx.translate(-0.96, 0);
  ctx.scale(swell, swell);

  // Rear ovipositor spur / chitin tail spikes
  shadedPoly(ctx, [[-0.58, -0.22], [-0.88, -0.34], [-0.52, -0.02]], dL, dM, dS, INK, 0.048);
  shadedPoly(ctx, [[-0.58, 0.22], [-0.88, 0.34], [-0.52, 0.02]], dL, dM, dS, INK, 0.048);
  shadedPoly(ctx, [[-0.64, -0.14], [-0.90, 0], [-0.64, 0.14]], dL, dM, dS, INK, 0.048);

  // Lateral carapace defensive spines flanking the clutch
  for (const side of [-1, 1]) {
    shadedPoly(
      ctx,
      [[-0.36, side * 0.62], [-0.58, side * 0.86], [-0.08, side * 0.66]],
      dL, dM, dS, INK, 0.044
    );
  }

  // Huge bulbous chitin brood abdomen shell
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.68, 0);
      c.quadraticCurveTo(-0.64, -0.76, 0.04, -0.78);
      c.quadraticCurveTo(0.66, -0.72, 0.72, 0);
      c.quadraticCurveTo(0.66, 0.72, 0.04, 0.78);
      c.quadraticCurveTo(-0.64, 0.76, -0.68, 0);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.58, -0.72, 0.62, 0.74, bL, bM, bS),
    INK,
    0.064
  );

  // Dark recessed translucent brood cavity cradle
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.54, 0);
      c.quadraticCurveTo(-0.48, -0.58, 0.04, -0.56);
      c.quadraticCurveTo(0.50, -0.50, 0.54, 0);
      c.quadraticCurveTo(0.50, 0.50, 0.04, 0.56);
      c.quadraticCurveTo(-0.48, 0.58, -0.54, 0);
      c.closePath();
    },
    flash ? '#d8ecff' : '#051a22',
    INK,
    0.052
  );

  // 3 oversized translucent embryonic egg chambers
  drawEggChamber(ctx, -0.18, -0.26, 0.25, 0.19, -0.25, pal, opts);
  drawEggChamber(ctx, 0.22, 0.08, 0.24, 0.20, 0.35, pal, opts);
  drawEggChamber(ctx, -0.20, 0.26, 0.23, 0.18, 0.18, pal, opts);

  if (!flash) {
    // Upper chitin rim highlight arc
    inkLine(ctx, [[-0.44, -0.56], [0.02, -0.68], [0.44, -0.52]], 'rgba(182, 255, 240, 0.38)', 0.03);
    // Subtle glowing seam vein on outer shell when ENRAGED / WINDUP
    if (pal.egg.seamCore) {
      inkLine(ctx, [[-0.52, -0.38], [-0.36, -0.54]], pal.egg.seam, 0.044);
      inkLine(ctx, [[-0.52, -0.38], [-0.36, -0.54]], pal.egg.seamCore, 0.016);
      inkLine(ctx, [[-0.52, 0.38], [-0.36, 0.54]], pal.egg.seam, 0.044);
      inkLine(ctx, [[-0.52, 0.38], [-0.36, 0.54]], pal.egg.seamCore, 0.016);
    }
  }

  ctx.restore();
}

function drawThorax(ctx, pal, opts) {
  const { flash } = opts;
  const [bL, bM, bS] = pal.body;
  const [dL, dM, dS] = pal.dark;

  // Rear overlapping dorsal thorax plate
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.46, -0.44);
      c.quadraticCurveTo(0.02, -0.62, 0.42, -0.42);
      c.quadraticCurveTo(0.50, 0, 0.42, 0.42);
      c.quadraticCurveTo(0.02, 0.62, -0.46, 0.44);
      c.quadraticCurveTo(-0.34, 0, -0.46, -0.44);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.42, -0.56, 0.44, 0.56, bL, bM, bS),
    INK,
    0.06
  );

  // Forward armored collar plate
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.0, -0.48);
      c.quadraticCurveTo(0.38, -0.54, 0.60, -0.30);
      c.quadraticCurveTo(0.66, 0, 0.60, 0.30);
      c.quadraticCurveTo(0.38, 0.54, 0.0, 0.48);
      c.quadraticCurveTo(0.14, 0, 0.0, -0.48);
      c.closePath();
    },
    makeLinearGrad(ctx, 0.04, -0.46, 0.60, 0.46, dL, dM, dS),
    INK,
    0.056
  );

  if (!flash) {
    // Inter-plate fissure seam (glows cyan in WINDUP, crimson in ENRAGED!)
    const seamPts = [[0.02, -0.40], [0.14, 0], [0.02, 0.40]];
    if (pal.egg.seamCore) {
      inkLine(ctx, seamPts, pal.egg.seam, 0.056);
      inkLine(ctx, seamPts, pal.egg.seamCore, 0.02);
    } else {
      inkLine(ctx, seamPts, '#041a22', 0.044);
    }

    // Center dorsal ridge crest spines
    inkLine(ctx, [[-0.28, 0], [0.44, 0]], '#051f28', 0.042);
    inkLine(ctx, [[-0.30, -0.36], [0.06, -0.46]], 'rgba(182, 255, 240, 0.40)', 0.028);
    shadedPoly(ctx, [[-0.22, -0.10], [-0.02, 0], [-0.22, 0.10], [-0.14, 0]], dL, dM, dS, INK, 0.032);
  }
}

function drawQueenHeadAndMandibles(ctx, pal, opts, phase) {
  const { flash, windup, strike, enraged, recovery } = opts;
  const [dL, dM, dS] = pal.dark;
  const [bL, bM, bS] = pal.bone;
  const open = strike ? 0.30 : windup ? 0.24 : enraged ? 0.18 : recovery ? -0.06 : 0.06 + Math.sin(phase * 1.4) * 0.03;

  ctx.save();
  ctx.translate(0.56, 0);

  // 1. Dark venomous gullet behind mandibles
  pathFillStroke(
    ctx,
    (c) => {
      c.ellipse(0.32, 0, 0.24, 0.24 + Math.max(0, open) * 0.55, 0, 0, Math.PI * 2);
    },
    flash ? '#d8ecff' : enraged ? '#24050e' : '#061921',
    INK,
    0.052
  );

  // 2. Massive curved serrated ivory mandibles (replaces blocky wrench-shaped C-clamps!)
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(1, side);
    ctx.translate(0.24, 0.22);
    ctx.rotate(open);
    const traceMandible = (c) => {
      c.moveTo(-0.06, -0.04);
      c.quadraticCurveTo(0.28, 0.02, 0.58, 0.16);
      c.quadraticCurveTo(0.76, -0.04, 0.62, -0.28);
      c.quadraticCurveTo(0.50, -0.04, 0.34, 0.01);
      c.lineTo(0.24, -0.07);
      c.lineTo(0.14, 0.02);
      c.lineTo(-0.06, 0.10);
      c.closePath();
    };
    pathFillStroke(
      ctx,
      traceMandible,
      makeLinearGrad(ctx, -0.04, -0.22, 0.66, 0.16, bS, bM, bL),
      null,
      0
    );
    if (!flash) {
      // Caustic/crimson-coated mandible tip clipped cleanly inside blade contour!
      ctx.save();
      ctx.beginPath();
      traceMandible(ctx);
      ctx.clip();
      poly(
        ctx,
        [[0.46, -0.32], [0.80, -0.32], [0.80, 0.06], [0.46, -0.08]],
        enraged ? '#ff3658' : '#5ef7da',
        null,
        0
      );
      ctx.restore();
    }
    ctx.beginPath();
    traceMandible(ctx);
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.052;
    ctx.stroke();
    ctx.restore();
  }

  // 3. Crowned queen cephalic shield with lateral chitin horns
  for (const side of [-1, 1]) {
    shadedPoly(
      ctx,
      [[-0.08, side * 0.26], [0.06, side * 0.52], [0.24, side * 0.28]],
      dL, dM, dS, INK, 0.044
    );
  }
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.18, -0.28);
      c.quadraticCurveTo(0.12, -0.44, 0.40, -0.24);
      c.quadraticCurveTo(0.36, 0, 0.40, 0.24);
      c.quadraticCurveTo(0.12, 0.44, -0.18, 0.28);
      c.quadraticCurveTo(-0.10, 0, -0.18, -0.28);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.16, -0.38, 0.38, 0.38, dL, dM, dS),
    INK,
    0.058
  );

  if (!flash) {
    // 4 recessed predatory eyes (amber normal, blazing crimson ENRAGED, dim RECOVERY)
    const irisCol = recovery ? '#5c5240' : enraged ? '#ff3658' : windup ? '#ffe675' : '#ffbf3b';
    const glintCol = recovery ? '#8c806a' : enraged ? '#ffd6de' : '#fff8d4';
    const eyes = [
      [0.24, -0.14, 0.066, 0.052],
      [0.24, 0.14, 0.066, 0.052],
      [0.08, -0.22, 0.042, 0.036],
      [0.08, 0.22, 0.042, 0.036],
    ];
    for (const [ex, ey, rx, ry] of eyes) {
      ctx.beginPath();
      ctx.ellipse(ex, ey, rx * 1.28, ry * 1.28, 0, 0, Math.PI * 2);
      ctx.fillStyle = '#071016';
      ctx.fill();
      ctx.beginPath();
      ctx.ellipse(ex + 0.01, ey, rx * 0.82, ry * 0.8, 0, 0, Math.PI * 2);
      ctx.fillStyle = irisCol;
      ctx.fill();
      ctx.beginPath();
      ctx.arc(ex + 0.02, ey - ry * 0.22, 0.016, 0, Math.PI * 2);
      ctx.fillStyle = glintCol;
      ctx.fill();
    }
  }

  // 4. WINDUP: tense glowing caustic/crimson orb gathering between open mandibles!
  if (windup) {
    const ox = 0.62;
    const or = 0.19;
    pathFillStroke(
      ctx,
      (c) => {
        c.arc(ox, 0, or, 0, Math.PI * 2);
      },
      makeLinearGrad(ctx, ox - or, -or, ox + or, or, pal.egg.sac[0], pal.egg.sac[1], pal.egg.sac[2]),
      INK,
      0.048
    );
    if (!flash) {
      ctx.beginPath();
      ctx.arc(ox - 0.05, -0.05, 0.05, 0, Math.PI * 2);
      ctx.fillStyle = '#ffffff';
      ctx.fill();
    }
  }

  ctx.restore();
}

function drawStrikeBurst(ctx, enraged, flash) {
  const outerCol = flash ? '#ffffff' : enraged ? '#ff2e50' : '#3bf2d2';
  const innerCol = flash ? '#ffffff' : enraged ? '#ffe8c2' : '#eafff8';

  ctx.save();
  ctx.translate(1.16, 0.0);

  // Hand-inked double caustic/crimson spit-slash crescent (stays strictly inside x <= 1.90!)
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.08, -0.68);
      c.quadraticCurveTo(0.70, 0.0, 0.08, 0.68);
      c.quadraticCurveTo(0.46, 0.0, 0.02, -0.52);
      c.closePath();
    },
    outerCol,
    INK,
    0.044
  );
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.16, -0.46);
      c.quadraticCurveTo(0.56, 0.0, 0.16, 0.46);
      c.quadraticCurveTo(0.38, 0.0, 0.12, -0.34);
      c.closePath();
    },
    innerCol,
    null,
    0
  );

  if (enraged && !flash) {
    poly(ctx, [[0.50, -0.48], [0.70, -0.56], [0.56, -0.36]], '#ffe6b8', INK, 0.024);
    poly(ctx, [[0.48, 0.46], [0.68, 0.54], [0.54, 0.34]], '#ff3658', INK, 0.024);
  }

  ctx.restore();
}

function drawParts(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const action = dead ? 'DEAD' : (e.actionState || 'CHASE');
  const enraged = !dead && !!e.enraged;
  const windup = action === 'WINDUP';
  const strike = action === 'STRIKE';
  const recovery = action === 'RECOVERY';

  const opts = { enraged, windup, strike, recovery, flash };
  const pal = getPalettes(opts);
  const phase = dead ? 0 : fc * 0.16;

  beginSkin(ctx, e);

  if (enraged && !strike) {
    ctx.scale(1.04, 1.04);
  } else if (recovery) {
    ctx.scale(0.95, 0.96);
  } else if (windup) {
    ctx.scale(0.97, 1.03);
    ctx.translate(-0.04, 0);
  } else if (strike) {
    ctx.translate(0.06, 0);
  }

  // Slight horizontal centering so abdomen (-1.86) + mandibles/burst (+1.86) fit uniformly
  ctx.translate(0.06, 0);

  // 1. 6 radially fanned armored insectoid legs
  for (let i = 0; i < 3; i++) {
    drawQueenLeg(ctx, i, -1, phase, opts, pal);
    drawQueenLeg(ctx, i, 1, phase, opts, pal);
  }

  // 2. Huge bulbous translucent brood abdomen with 3 coiled-larva egg chambers
  drawAbdomen(ctx, pal, opts, phase);

  // 3. Layered chitin thorax plates with glowing seams
  drawThorax(ctx, pal, opts);

  // 4. Crowned queen head & curved serrated ivory mandibles
  drawQueenHeadAndMandibles(ctx, pal, opts, phase);

  // 5. Hand-inked double caustic/crimson burst on STRIKE / ENRAGED_STRIKE
  if (strike) {
    drawStrikeBurst(ctx, enraged, flash);
  }

  endSkin(ctx);
}

export const animationFrequency = 0.16;
export function draw(e) {
  drawParts(e);
}
export function drawBody(e) {
  drawParts(e);
}
export function drawLive() {}
