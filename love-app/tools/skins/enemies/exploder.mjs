/**
 * love-app/tools/skins/enemies/exploder.mjs
 * #2 — Carniçal do Pavio (EXPLODER)
 * Neo-Arcane / Gothic Ink overhaul:
 * - Scorched cadaveric guinea pig stuffed with volatile sulfur oil
 * - Bloated incandescent belly cavity crossed by stretched flesh ribs & riveted leather strap
 * - Riveted iron wick collar, braided curved rope fuse, 3-layer hand-inked Gothic flame
 * - Screaming charred skull with recessed amber eye & glowing throat
 * - Unified bent trousers/boots in a frantic running stride (6 combat / 4 Bestiary HD frames)
 * - Dramatic WINDUP coil and bloated glowing-fissure FUSE state
 *
 * Envelope guardrail: all pixels stay inside ~[-1.20..+1.30] x [-1.46..+1.12] radius units
 * so scaleFactor=2.8 stays locked across all poses in mobs_atlas.json.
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
  eyeSocketEmber,
  metalRivet,
  makeLinearGrad,
  flashRamp,
} from '../skinStyle.mjs';

const SKIN = ['#8d7463', '#634d42', '#342423'];
const SKIN_BACK = ['#665147', '#45342e', '#231819'];
const CARCASS = ['#5e2d28', '#3a181e', '#1e0d13'];
const CLOTH = ['#4d3834', '#332325', '#1d1316'];
const CLOTH_BACK = ['#372726', '#23181a', '#140e11'];
const TROUSERS = ['#433b44', '#2b252e', '#171319'];
const TROUSERS_BACK = ['#2c262e', '#1c181f', '#100d13'];
const STRAP = ['#47342b', '#30221d', '#1b1210'];
const IRON = ['#8d95a3', '#5c6472', '#2d323d'];

function drawBentStrip(ctx, x0, y0, x1, y1, x2, y2, w0, w1, w2, lightCol, midCol, shadeCol, outline = INK, width = 0.046) {
  const d0x = x1 - x0;
  const d0y = y1 - y0;
  const l0 = Math.hypot(d0x, d0y) || 0.001;
  const n0x = -d0y / l0;
  const n0y = d0x / l0;

  const d1x = x2 - x1;
  const d1y = y2 - y1;
  const l1 = Math.hypot(d1x, d1y) || 0.001;
  const n1x = -d1y / l1;
  const n1y = d1x / l1;

  let mx = n0x + n1x;
  let my = n0y + n1y;
  const ml = Math.hypot(mx, my);
  if (ml > 0.001) {
    mx /= ml;
    my /= ml;
  } else {
    mx = n0x;
    my = n0y;
  }

  const pts = [
    [x0 + n0x * w0, y0 + n0y * w0],
    [x1 + mx * w1, y1 + my * w1],
    [x2 + n1x * w2, y2 + n1y * w2],
    [x2 - n1x * w2, y2 - n1y * w2],
    [x1 - mx * w1, y1 - my * w1],
    [x0 - n0x * w0, y0 - n0y * w0],
  ];

  const minX = Math.min(x0, x1, x2) - w0;
  const minY = Math.min(y0, y1, y2) - w0;
  const maxX = Math.max(x0, x1, x2) + w0;
  const maxY = Math.max(y0, y1, y2) + w0;
  shadedPoly(ctx, pts, lightCol, midCol, shadeCol, outline, width, [minX, minY, maxX, maxY]);
}

function drawBoot(ctx, ax, ay, tilt, isBack, flash) {
  ctx.save();
  ctx.translate(ax, ay);
  ctx.rotate(tilt);
  const [bL, bM, bS] = flash
    ? flashRamp(true)
    : isBack
      ? ['#241f23', '#181418', '#0e0b0e']
      : ['#362d31', '#221c20', '#120f12'];
  const soleCol = flash ? '#d8ecff' : '#0f0c0f';

  shadedPoly(
    ctx,
    [[-0.12, -0.06], [0.09, -0.05], [0.12, 0.05], [0.24, 0.11], [0.22, 0.19], [-0.14, 0.19]],
    bL, bM, bS, INK, 0.044
  );
  poly(ctx, [[-0.15, 0.148], [0.23, 0.148], [0.22, 0.20], [-0.14, 0.20]], soleCol, INK, 0.032);
  if (!flash && !isBack) {
    inkLine(ctx, [[-0.09, -0.01], [0.07, 0.0]], 'rgba(218, 198, 180, 0.30)', 0.02);
  }
  ctx.restore();
}

function drawLeg(ctx, hx, hy, kx, ky, ax, ay, tilt, isBack, flash) {
  const [tL, tM, tS] = flashRamp(flash, ...(isBack ? TROUSERS_BACK : TROUSERS));
  drawBentStrip(
    ctx,
    hx, hy, kx, ky, ax, ay,
    isBack ? 0.14 : 0.155,
    isBack ? 0.115 : 0.128,
    isBack ? 0.092 : 0.10,
    tL, tM, tS,
    INK,
    isBack ? 0.044 : 0.046
  );
  if (!flash && !isBack) {
    inkLine(ctx, [[kx - 0.06, ky + 0.01], [kx + 0.07, ky - 0.01]], INK_SOFT, 0.022);
  }
  drawBoot(ctx, ax, ay, tilt, isBack, flash);
}

function drawClawHand(ctx, hx, hy, angle, scale, isBack, urgent, flash) {
  ctx.save();
  ctx.translate(hx, hy);
  ctx.rotate(angle);
  ctx.scale(scale, scale);

  const [sL, sM, sS] = flashRamp(flash, ...(isBack ? SKIN_BACK : SKIN));
  const [cL, cM, cS] = flash
    ? flashRamp(true)
    : urgent
      ? ['#ffd48a', '#f27c24', '#7a2510']
      : isBack
        ? ['#a89e8c', '#7c7364', '#464037']
        : [BONE_LIGHT, BONE_MID, BONE_DARK];

  shadedPoly(ctx, [[0.06, -0.09], [0.27, -0.14], [0.14, -0.01]], cL, cM, cS, INK, 0.032);
  shadedPoly(ctx, [[0.09, -0.01], [0.32, 0.02], [0.10, 0.08]], cL, cM, cS, INK, 0.032);
  shadedPoly(ctx, [[0.04, 0.06], [0.24, 0.17], [0.01, 0.12]], cL, cM, cS, INK, 0.032);
  shadedPoly(ctx, [[-0.10, -0.09], [0.08, -0.10], [0.16, 0.0], [0.11, 0.11], [-0.07, 0.11]], sL, sM, sS, INK, 0.04);
  ctx.restore();
}

function drawArm(ctx, sx, sy, ex, ey, hx, hy, handAngle, isBack, urgent, flash) {
  const [sL, sM, sS] = flashRamp(flash, ...(isBack ? SKIN_BACK : SKIN));
  const [cL, cM, cS] = flashRamp(flash, ...(isBack ? CLOTH_BACK : CLOTH));

  // Forearm
  drawBentStrip(ctx, ex, ey, (ex + hx) * 0.5, (ey + hy) * 0.5, hx, hy, 0.092, 0.082, 0.072, sL, sM, sS, INK, 0.04);
  // Hand
  drawClawHand(ctx, hx, hy, handAngle, isBack ? 0.86 : 0.96, isBack, urgent, flash);

  // Torn scorched sleeve overlapping shoulder -> elbow
  const dx = ex - sx;
  const dy = ey - sy;
  const len = Math.hypot(dx, dy) || 0.001;
  const ux = dx / len;
  const uy = dy / len;
  const nx = -uy;
  const ny = ux;
  const ws = isBack ? 0.125 : 0.145;
  const wc = isBack ? 0.105 : 0.12;

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(sx + nx * ws - ux * 0.05, sy + ny * ws - uy * 0.05);
      c.lineTo(ex + nx * wc + ux * 0.02, ey + ny * wc + uy * 0.02);
      c.lineTo(ex + nx * (wc * 0.25) - ux * 0.04, ey + ny * (wc * 0.25) - uy * 0.04);
      c.lineTo(ex - nx * wc - ux * 0.01, ey - ny * wc - uy * 0.01);
      c.lineTo(sx - nx * ws - ux * 0.04, sy - ny * ws - uy * 0.04);
      c.quadraticCurveTo(sx - ux * 0.11, sy - uy * 0.11, sx + nx * ws - ux * 0.05, sy + ny * ws - uy * 0.05);
      c.closePath();
    },
    makeLinearGrad(
      ctx,
      Math.min(sx, ex) - ws,
      Math.min(sy, ey) - ws,
      Math.max(sx, ex) + ws,
      Math.max(sy, ey) + ws,
      cL,
      cM,
      cS
    ),
    INK,
    isBack ? 0.04 : 0.044
  );
  if (!flash && !isBack) {
    inkLine(
      ctx,
      [
        [ex - nx * (wc * 0.78) - ux * 0.06, ey - ny * (wc * 0.78) - uy * 0.06],
        [ex + nx * (wc * 0.72) - ux * 0.05, ey + ny * (wc * 0.72) - uy * 0.05],
      ],
      INK_SOFT,
      0.022
    );
  }
}

function drawSulfurCarcass(ctx, inflate, fuse, windup, flash) {
  const [bL, bM, bS] = flashRamp(flash, ...CARCASS);

  // Outer bloated charred carcass silhouette
  const traceBody = (c) => {
    c.moveTo(-0.76 - inflate * 0.7, 0.44 + inflate * 0.2);
    c.quadraticCurveTo(-0.98 - inflate, -0.06, -0.78 - inflate * 0.6, -0.56 - inflate * 0.4);
    c.quadraticCurveTo(-0.56, -0.82 - inflate * 0.5, -0.14, -0.74 - inflate * 0.4);
    c.quadraticCurveTo(0.28 + inflate * 0.4, -0.66 - inflate * 0.2, 0.48 + inflate * 0.7, -0.22);
    c.quadraticCurveTo(0.56 + inflate * 0.85, 0.24, 0.36 + inflate * 0.5, 0.58 + inflate * 0.35);
    c.lineTo(0.16, 0.68 + inflate * 0.45);
    c.lineTo(0.0, 0.58 + inflate * 0.35);
    c.lineTo(-0.18, 0.74 + inflate * 0.5);
    c.lineTo(-0.42, 0.60 + inflate * 0.35);
    c.lineTo(-0.62, 0.68 + inflate * 0.35);
    c.closePath();
  };

  pathFillStroke(
    ctx,
    traceBody,
    makeLinearGrad(ctx, -0.86, -0.78, 0.52, 0.72, bL, bM, bS),
    INK,
    0.052
  );

  // Subtle rim highlight along upper-left charred shoulder
  if (!flash) {
    inkLine(ctx, [[-0.78 - inflate * 0.5, -0.34], [-0.62, -0.66 - inflate * 0.3], [-0.30, -0.72 - inflate * 0.3]], 'rgba(220, 152, 118, 0.26)', 0.024);
  }

  // Distended glowing sulfur-oil belly cavity at (-0.14, +0.06)
  const cx = -0.14;
  const cy = 0.06;
  const rx = 0.47 + inflate * 0.85;
  const ry = 0.51 + inflate * 0.85;

  ctx.beginPath();
  ctx.ellipse(cx, cy, rx, ry, -0.06, 0, Math.PI * 2);
  if (flash) {
    ctx.fillStyle = '#ffffff';
  } else {
    const bellyGrad = ctx.createRadialGradient(
      cx - rx * 0.24,
      cy - ry * 0.22,
      rx * 0.08,
      cx,
      cy,
      ry * 1.05
    );
    if (fuse) {
      bellyGrad.addColorStop(0.0, '#fff9dc');
      bellyGrad.addColorStop(0.42, '#ffd466');
      bellyGrad.addColorStop(0.84, '#ff7b1c');
      bellyGrad.addColorStop(1.0, '#c43a0c');
    } else if (windup) {
      bellyGrad.addColorStop(0.0, '#fff0a8');
      bellyGrad.addColorStop(0.45, '#ffa42b');
      bellyGrad.addColorStop(0.88, '#d94814');
      bellyGrad.addColorStop(1.0, '#8f220e');
    } else {
      bellyGrad.addColorStop(0.0, '#ffdc7a');
      bellyGrad.addColorStop(0.48, '#ff881a');
      bellyGrad.addColorStop(0.86, '#b83212');
      bellyGrad.addColorStop(1.0, '#6e190c');
    }
    ctx.fillStyle = bellyGrad;
  }
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.044;
  ctx.stroke();

  if (!flash) {
    // Stretched dark flesh ribs / sinew bands curving over the sulfur belly
    const ribColor = '#32141a';
    ctx.save();
    ctx.beginPath();
    ctx.ellipse(cx, cy, rx - 0.01, ry - 0.01, -0.06, 0, Math.PI * 2);
    ctx.clip();

    // Left stretched rib arches
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(cx - rx * 0.96, cy - ry * 0.56);
        c.quadraticCurveTo(cx - rx * 0.25, cy - ry * 0.36, cx - rx * 0.14, cy - ry * 0.22);
        c.quadraticCurveTo(cx - rx * 0.36, cy - ry * 0.20, cx - rx * 0.98, cy - ry * 0.34);
        c.closePath();
      },
      ribColor,
      INK,
      0.022
    );
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(cx - rx * 1.02, cy - ry * 0.04);
        c.quadraticCurveTo(cx - rx * 0.34, cy + ry * 0.04, cx - rx * 0.20, cy + ry * 0.18);
        c.quadraticCurveTo(cx - rx * 0.44, cy + ry * 0.20, cx - rx * 1.0, cy + ry * 0.16);
        c.closePath();
      },
      ribColor,
      INK,
      0.022
    );
    // Right stretched rib arch
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(cx + rx * 0.96, cy - ry * 0.32);
        c.quadraticCurveTo(cx + rx * 0.42, cy - ry * 0.18, cx + rx * 0.30, cy - ry * 0.04);
        c.quadraticCurveTo(cx + rx * 0.50, cy - ry * 0.02, cx + rx * 0.98, cy - ry * 0.10);
        c.closePath();
      },
      ribColor,
      INK,
      0.022
    );

    // Subtle internal glowing fissures when priming or fusing
    if (windup || fuse) {
      const fCol = fuse ? '#fff9d6' : '#ffe394';
      inkLine(ctx, [[cx + 0.05, cy - 0.10], [cx + 0.26, cy - 0.24], [cx + 0.36, cy - 0.14]], fCol, fuse ? 0.036 : 0.022);
      inkLine(ctx, [[cx - 0.08, cy + 0.16], [cx + 0.12, cy + 0.30], [cx + 0.28, cy + 0.26]], fCol, fuse ? 0.032 : 0.02);
    }

    ctx.restore();

    // Outer carapace cracks glowing intensely in FUSE / WINDUP
    if (windup || fuse) {
      const cCol = fuse ? '#fff5c2' : '#ffaa38';
      const cw = fuse ? 0.04 : 0.026;
      inkLine(ctx, [[-0.58 - inflate * 0.4, -0.32], [-0.74 - inflate * 0.6, -0.44], [-0.82 - inflate * 0.7, -0.30]], cCol, cw);
      inkLine(ctx, [[0.28 + inflate * 0.5, -0.26], [0.44 + inflate * 0.7, -0.38], [0.48 + inflate * 0.7, -0.22]], cCol, cw);
      if (fuse) {
        inkLine(ctx, [[-0.24, -0.44], [-0.28, -0.62], [-0.14, -0.68]], '#fff8d4', 0.036);
        inkLine(ctx, [[-0.14, 0.56], [-0.18, 0.69], [-0.04, 0.66]], '#fff8d4', 0.03);
      }
    }
  }

  // Diagonal riveted charred leather containment strap across the belly
  const [stL, stM, stS] = flashRamp(flash, ...STRAP);
  shadedPoly(
    ctx,
    [
      [-0.64 - inflate * 0.5, -0.36 - inflate * 0.2],
      [-0.50 - inflate * 0.45, -0.44 - inflate * 0.25],
      [0.34 + inflate * 0.55, 0.30 + inflate * 0.25],
      [0.20 + inflate * 0.5, 0.40 + inflate * 0.28],
    ],
    stL, stM, stS, INK, 0.036
  );

  // Small iron containment buckle on strap
  const [iL, iM, iS] = flashRamp(flash, ...IRON);
  shadedPoly(
    ctx,
    [[-0.20, -0.09], [-0.04, 0.04], [-0.11, 0.14], [-0.27, 0.01]],
    iL, iM, iS, INK, 0.03
  );
  if (!flash) {
    metalRivet(ctx, -0.48 - inflate * 0.35, -0.32 - inflate * 0.15, 0.024, '#cbd4e0');
    metalRivet(ctx, 0.18 + inflate * 0.42, 0.26 + inflate * 0.20, 0.024, '#cbd4e0');
  }
}

function drawWickAndFlame(ctx, progress, flick, fuse, windup, flash) {
  const [iL, iM, iS] = flashRamp(flash, ...IRON);

  // 1. Riveted iron wick collar socket anchored at (-0.34, -0.70)
  const collarY = -0.70 - (fuse ? 0.06 : windup ? 0.03 : 0);
  shadedPoly(
    ctx,
    [[-0.48, collarY - 0.06], [-0.20, collarY - 0.03], [-0.18, collarY + 0.09], [-0.50, collarY + 0.06]],
    iL, iM, iS, INK, 0.04
  );
  if (!flash) {
    metalRivet(ctx, -0.42, collarY + 0.0, 0.024, '#d8e2ee');
    metalRivet(ctx, -0.26, collarY + 0.02, 0.024, '#d8e2ee');
  }

  // 2. Curved braided rope fuse (tip aligns with hordeRenderer.lua live layer!)
  const wickX = -0.28 - progress * 0.04;
  const wickY = -1.04 + progress * 0.20;
  const ctrlX = -0.42 - progress * 0.02;
  const ctrlY = (collarY - 0.04 + wickY) * 0.5;

  // Rope outline
  ctx.beginPath();
  ctx.moveTo(-0.34, collarY - 0.04);
  ctx.quadraticCurveTo(ctrlX, ctrlY, wickX, wickY);
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.125;
  ctx.stroke();

  // Rope body
  ctx.strokeStyle = flash ? '#ffffff' : '#9c7852';
  ctx.lineWidth = 0.068;
  ctx.stroke();

  if (!flash) {
    // Braided diagonal hatch marks along the fuse
    inkLine(ctx, [[-0.38, collarY - 0.09], [-0.33, collarY - 0.12]], '#473020', 0.02);
    if (progress < 0.6) {
      inkLine(ctx, [[-0.38, wickY + 0.10], [-0.31, wickY + 0.07]], '#473020', 0.02);
    }
  }

  // 3. Hand-inked 3-layer Gothic flame (zero blurry glow)
  const fs = fuse ? 1.24 : windup ? 1.08 : 0.92;
  const sway = flick * (fuse ? 0.08 : 0.045);
  ctx.save();
  ctx.translate(wickX, wickY);
  ctx.scale(fs, fs);

  // Outer crimson-amber tongue
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0, 0.05);
      c.quadraticCurveTo(-0.18, -0.02, -0.14, -0.18);
      c.quadraticCurveTo(-0.08, -0.13, -0.04, -0.22);
      c.quadraticCurveTo(0.02 + sway, -0.34, 0.06 + sway, -0.40);
      c.quadraticCurveTo(0.10, -0.24, 0.16, -0.18);
      c.quadraticCurveTo(0.20, -0.02, 0, 0.05);
      c.closePath();
    },
    flash ? '#ffffff' : fuse ? '#ff6a1a' : '#e64217',
    INK,
    0.036
  );

  // Mid golden tongue
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0, 0.02);
      c.quadraticCurveTo(-0.11, -0.03, -0.07, -0.16);
      c.quadraticCurveTo(0.02 + sway * 0.7, -0.27, 0.04 + sway * 0.7, -0.29);
      c.quadraticCurveTo(0.09, -0.16, 0.10, -0.06);
      c.quadraticCurveTo(0.08, 0.02, 0, 0.02);
      c.closePath();
    },
    flash ? '#eef6ff' : fuse ? '#ffda66' : '#ffa724',
    null,
    0
  );

  // Crisp pale inner core
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0, 0.0);
      c.quadraticCurveTo(-0.055, -0.04, -0.025, -0.13);
      c.quadraticCurveTo(0.02 + sway * 0.4, -0.19, 0.055, -0.07);
      c.quadraticCurveTo(0.04, 0.0, 0, 0.0);
      c.closePath();
    },
    '#fff5d1',
    null,
    0
  );

  // Two crisp spark flecks (no soft blur)
  if (!flash) {
    poly(ctx, [[-0.22 - sway * 0.6, -0.24], [-0.18 - sway * 0.6, -0.30], [-0.14 - sway * 0.6, -0.24], [-0.18 - sway * 0.6, -0.20]], '#ffd670', INK, 0.018);
    if (fuse || windup) {
      poly(ctx, [[0.18 + sway, -0.30], [0.22 + sway, -0.36], [0.26 + sway, -0.30], [0.22 + sway, -0.26]], '#fff0b8', INK, 0.018);
    }
  }

  ctx.restore();
}

function drawHead(ctx, hx, hy, headRot, jawOpen, urgent, flash) {
  ctx.save();
  ctx.translate(hx, hy);
  ctx.rotate(headRot);

  const [sL, sM, sS] = flashRamp(flash, ...SKIN);

  // Open screaming throat cavity with molten sulfur-orange inner glow
  const jawY = jawOpen * 0.14;
  if (!flash) {
    poly(
      ctx,
      [[0.12, -0.03], [0.46, 0.0], [0.42, 0.20 + jawY], [0.08, 0.14 + jawY]],
      urgent ? '#ff9d2e' : '#b83c10',
      INK,
      0.028
    );
    poly(
      ctx,
      [[0.18, 0.02], [0.38, 0.04], [0.35, 0.15 + jawY * 0.7], [0.16, 0.12 + jawY * 0.6]],
      urgent ? '#fff0b3' : '#ffbf47',
      null,
      0
    );
  }

  // Lower screaming jaw
  shadedPoly(
    ctx,
    [[0.06, 0.09 + jawY], [0.46, 0.13 + jawY], [0.38, 0.28 + jawY], [0.16, 0.25 + jawY], [0.0, 0.15 + jawY * 0.4]],
    sL, sM, sS, INK, 0.044
  );

  // Jagged bone teeth
  const tCol = flash ? '#ffffff' : BONE_LIGHT;
  poly(ctx, [[0.24, -0.01], [0.30, 0.07], [0.34, -0.01]], tCol, INK, 0.018);
  poly(ctx, [[0.35, 0.0], [0.41, 0.08], [0.44, 0.0]], tCol, INK, 0.018);
  poly(ctx, [[0.27, 0.12 + jawY], [0.32, 0.05 + jawY * 0.6], [0.36, 0.12 + jawY]], tCol, INK, 0.018);

  // Faceted scorched cranium with brow ridge & soot marks
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.22, -0.20);
      c.quadraticCurveTo(-0.22, -0.50, 0.08, -0.52);
      c.quadraticCurveTo(0.36, -0.52, 0.49, -0.28);
      c.lineTo(0.53, -0.18);
      c.lineTo(0.46, -0.12);
      c.lineTo(0.50, -0.01);
      c.lineTo(0.44, 0.04);
      c.lineTo(0.16, 0.02);
      c.lineTo(-0.08, 0.10);
      c.quadraticCurveTo(-0.24, 0.0, -0.22, -0.20);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.18, -0.52, 0.48, 0.08, sL, sM, sS),
    INK,
    0.048
  );

  if (!flash) {
    // Curved soot smudge hugging the upper cranium
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.18, -0.26);
        c.quadraticCurveTo(-0.18, -0.49, 0.08, -0.50);
        c.quadraticCurveTo(0.24, -0.50, 0.30, -0.40);
        c.quadraticCurveTo(0.10, -0.34, -0.18, -0.26);
        c.closePath();
      },
      'rgba(18, 12, 16, 0.36)',
      null,
      0
    );
    poly(ctx, [[0.06, -0.09], [0.22, -0.07], [0.16, 0.03], [-0.02, 0.04]], 'rgba(24, 16, 20, 0.34)', null, 0);
    inkLine(ctx, [[0.18, -0.34], [0.41, -0.26]], INK_SOFT, 0.022);
    inkLine(ctx, [[-0.02, -0.44], [0.18, -0.45]], 'rgba(232, 202, 178, 0.32)', 0.02);

    // Recessed eye socket with crisp amber-gold ember
    eyeSocketEmber(
      ctx,
      0.34,
      -0.19,
      urgent ? 0.09 : 0.078,
      urgent ? 0.068 : 0.056,
      0.14,
      urgent ? '#ffbe2e' : '#f28218',
      '#fff5c4'
    );
  } else {
    poly(ctx, [[0.26, -0.23], [0.42, -0.21], [0.41, -0.14], [0.26, -0.16]], '#ffffff', null, 0);
  }

  ctx.restore();
}

function drawParts(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const fuse = !dead && e.fuseState === 'FUSE';
  const windup = !dead && e.combatState === 'WINDUP';
  const urgent = fuse || windup;

  // Match hordeRenderer.lua fuse progress cleanly (windup shows shorter wick)
  const progress = fuse
    ? Math.max(0.45, Math.min(0.95, 1 - (e.fuseTimer || 0) / 38))
    : windup
      ? 0.42
      : 0.0;

  // Frantic leaning sprint cycle (6 combat frames, 4 distinct Bestiary HD frames)
  const phase = dead ? 0 : fc * 0.28;
  const s = Math.sin(phase);
  const c = Math.cos(phase);
  const stride = dead ? 0.08 : fuse ? s * 0.10 : s * 0.29;
  const liftA = dead ? 0 : fuse ? 0 : Math.max(0, c) * 0.12;
  const liftB = dead ? 0 : fuse ? 0 : Math.max(0, -c) * 0.12;
  const bob = dead ? 0 : fuse ? Math.sin(phase * 2) * 0.04 : Math.abs(s) * -0.09;
  const inflate = fuse ? 0.12 : windup ? 0.05 : s * 0.015;
  const lean = fuse ? -0.08 : windup ? 0.10 : 0.14 + s * 0.04;
  const flick = dead ? 0 : Math.sin(phase * 2 + 0.7);

  beginSkin(ctx, e);

  // 1. Back leg (wide frantic sprint)
  const bx = -0.34 - stride * 0.9;
  const by = 0.84 - liftB;
  drawLeg(ctx, -0.28, 0.34, -0.38 - stride * 0.45, 0.60 - liftB * 0.4, bx, by, stride * 0.28 - 0.06, true, flash);

  // 2. Back arm (dark recessed, clearly separated behind torso — never crosses the wick!)
  const baX = fuse ? -0.82 : -0.78 - s * 0.14;
  const baY = fuse ? -0.20 : 0.28 + bob + s * 0.10;
  drawArm(ctx, -0.46, -0.06 + bob, -0.68, 0.12 + bob, baX, baY, fuse ? -2.45 : 2.35, true, urgent, flash);

  // 3. Front leg (lit trousers + boot)
  const fx = 0.24 + stride * 0.95;
  const fy = 0.86 - liftA;
  drawLeg(ctx, 0.14, 0.34, 0.24 + stride * 0.55, 0.60 - liftA * 0.4, fx, fy, -stride * 0.26 + 0.06, false, flash);

  // 4. Torso + Wick + Head + Front arm
  ctx.save();
  ctx.translate(0, bob);
  ctx.rotate(lean);

  drawSulfurCarcass(ctx, inflate, fuse, windup, flash);
  if (!dead) {
    drawWickAndFlame(ctx, progress, flick, fuse, windup, flash);
  }
  drawHead(
    ctx,
    0.42 + inflate * 0.3,
    -0.44 - inflate * 0.25 + (fuse ? -0.05 : c * 0.03),
    fuse ? -0.36 : windup ? -0.22 : 0.08 + c * 0.06,
    fuse ? 1.0 : windup ? 0.82 : 0.48 + Math.max(0, s) * 0.2,
    urgent,
    flash
  );

  // Front arm pumping dynamically in CHASE or flailing outward in FUSE
  if (fuse) {
    drawArm(ctx, 0.26, -0.06, 0.64, -0.24, 0.92, -0.02, -0.15, false, true, flash);
  } else if (windup) {
    drawArm(ctx, 0.24, -0.04, 0.58, 0.12, 0.84, 0.34, 0.45, false, true, flash);
  } else {
    const sw = s * 0.14;
    drawArm(ctx, 0.22, -0.04, 0.52 + sw * 0.4, 0.20, 0.78 + sw, 0.42 - c * 0.08, 0.55 - sw * 0.8, false, false, flash);
  }

  ctx.restore();
  endSkin(ctx);
}

export const animationFrequency = 0.28;
export function draw(e) {
  drawParts(e);
}
export function drawBody(e) {
  drawParts(e);
}
export function drawLive() {}
