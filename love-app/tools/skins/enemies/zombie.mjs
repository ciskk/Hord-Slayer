/**
 * love-app/tools/skins/enemies/zombie.mjs
 * #1 — Zumbi Operário (ZOMBIE)
 * Neo-Arcane / Gothic Ink overhaul with 4 distinct Imperial Catacomb Worker variants (v0..v3),
 * sculpted hunched anatomy, unified bent trousers, tailored tattered sleeves, top-left lighting
 * planes, expressive 4-frame shambling gait, dramatic WINDUP / STRIKE poses, and clean curved
 * claw-slash crescent.
 *
 * Envelope guardrail: all pixels stay inside ~[-1.25..+1.75] x [-1.32..+1.16] radius units
 * so scaleFactor=2.8 stays locked across all poses in mobs_atlas.json.
 */

import { getSkinCtx, getSkinFrameCount, getRelativeAimAngle } from '../skinContext.mjs';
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

const VARIANTS = [
  // v0 — Operário da Escavação (showcase in Bestiary HD)
  {
    skin: ['#9fb08b', '#778b68', '#3f4f3c'],
    skinBack: ['#748567', '#536449', '#2b3629'],
    tunic: ['#9c6c46', '#7a4f31', '#4a2e1e'],
    tunicBack: ['#6a4830', '#4d3121', '#2d1c13'],
    trousers: ['#4b5168', '#353a4d', '#222634'],
    trousersBack: ['#313646', '#232634', '#161822'],
    strap: ['#4f392c', '#3c2b22', '#261a14'],
    metal: ['#d2b06b', '#b88f4a', '#6d5124'],
    hair: ['#3e4740', '#252b26', '#141815'],
    headgear: 'hair',
    accent: 'suspender',
  },
  // v1 — Minerador das Galerias
  {
    skin: ['#95ae9a', '#698774', '#364a42'],
    skinBack: ['#6b8373', '#496154', '#25342e'],
    tunic: ['#647f9e', '#455d7a', '#28374d'],
    tunicBack: ['#445970', '#2e3f54', '#1a2533'],
    trousers: ['#494e61', '#323645', '#20232e'],
    trousersBack: ['#2f3340', '#20232e', '#151720'],
    strap: ['#4a3a30', '#362922', '#221914'],
    metal: ['#a8b4c4', '#748091', '#3a4250'],
    helm: ['#8996a8', '#5b6578', '#2d3440'],
    headgear: 'helmet',
    accent: 'belt',
  },
  // v2 — Carregador da Cripta
  {
    skin: ['#a6ad84', '#808a60', '#484f34'],
    skinBack: ['#7b8260', '#5a6242', '#303523'],
    tunic: ['#9e4b4d', '#783338', '#481e24'],
    tunicBack: ['#6b3337', '#4d2227', '#2c1317'],
    trousers: ['#4a4c5e', '#323442', '#1f202b'],
    trousersBack: ['#2f313f', '#20222d', '#14151e'],
    strap: ['#4d3c39', '#3a2d2b', '#241c1b'],
    metal: ['#c4a472', '#8f7248', '#4f3e26'],
    wrap: ['#d4ccb6', '#aba28c', '#696252'],
    headgear: 'patch_hair',
    accent: 'apron',
  },
  // v3 — Coveiro Enfaixado
  {
    skin: ['#98a391', '#717d6c', '#3c443b'],
    skinBack: ['#6d7868', '#4e584a', '#282f27'],
    tunic: ['#9d8f75', '#7a6d56', '#4b4235'],
    tunicBack: ['#6c6250', '#4e4638', '#2f2a22'],
    trousers: ['#474a59', '#303340', '#1d1f29'],
    trousersBack: ['#2d303c', '#1e202b', '#13151d'],
    strap: ['#5e4a3b', '#46372c', '#2a211b'],
    metal: ['#b0a48d', '#7c715e', '#463e33'],
    bandage: ['#dcd3bc', '#b7ae96', '#726a57'],
    headgear: 'bandage',
    accent: 'pauldron',
  },
];

/**
 * Draws a unified bent anatomical quad strip from p0 -> p1 -> p2 with widths w0 -> w1 -> w2.
 * Eliminates rounded capsule joint seams at knees and elbows.
 */
function drawBentStrip(ctx, x0, y0, x1, y1, x2, y2, w0, w1, w2, lightCol, midCol, shadeCol, outline = INK, width = 0.048, roundEnd = false) {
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

  // Average normal at the knee/elbow bend for a clean mitered crease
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

  if (roundEnd) {
    const ang = Math.atan2(d1y, d1x);
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(pts[0][0], pts[0][1]);
        c.lineTo(pts[1][0], pts[1][1]);
        c.lineTo(pts[2][0], pts[2][1]);
        c.arc(x2, y2, w2, ang + Math.PI * 0.5, ang - Math.PI * 0.5, true);
        c.lineTo(pts[4][0], pts[4][1]);
        c.lineTo(pts[5][0], pts[5][1]);
        c.closePath();
      },
      makeLinearGrad(ctx, minX, minY, maxX, maxY, lightCol, midCol, shadeCol),
      outline,
      width
    );
  } else {
    shadedPoly(ctx, pts, lightCol, midCol, shadeCol, outline, width, [minX, minY, maxX, maxY]);
  }
}

function drawBoot(ctx, ax, ay, tilt, isBack, flash) {
  ctx.save();
  ctx.translate(ax, ay);
  ctx.rotate(tilt);
  const [bL, bM, bS] = flash
    ? flashRamp(true)
    : isBack
      ? ['#26232d', '#1b1921', '#100e14']
      : ['#3e3842', '#28242e', '#151218'];
  const soleCol = flash ? '#d8ecff' : isBack ? '#0e0c12' : '#121016';

  shadedPoly(
    ctx,
    [
      [-0.13, -0.07],
      [0.09, -0.06],
      [0.12, 0.05],
      [0.25, 0.12],
      [0.23, 0.21],
      [-0.15, 0.21],
    ],
    bL, bM, bS,
    INK,
    0.046
  );
  poly(
    ctx,
    [[-0.16, 0.165], [0.24, 0.165], [0.23, 0.22], [-0.15, 0.22]],
    soleCol,
    INK,
    0.036
  );
  if (!flash && !isBack) {
    inkLine(ctx, [[-0.10, -0.015], [0.08, -0.005]], 'rgba(205, 200, 192, 0.35)', 0.022);
    inkLine(ctx, [[0.09, 0.085], [0.16, 0.145]], 'rgba(220, 214, 202, 0.28)', 0.02);
  }
  ctx.restore();
}

function drawLeg(ctx, hipX, hipY, kneeX, kneeY, ankX, ankY, tilt, isBack, flash, v) {
  const [tL, tM, tS] = flashRamp(flash, ...(isBack ? v.trousersBack : v.trousers));
  drawBentStrip(
    ctx,
    hipX, hipY, kneeX, kneeY, ankX, ankY,
    isBack ? 0.155 : 0.17,
    isBack ? 0.125 : 0.138,
    isBack ? 0.102 : 0.11,
    tL, tM, tS,
    INK,
    isBack ? 0.046 : 0.048,
    false
  );
  if (!flash && !isBack) {
    // Subtle knee fold crease + outer thigh highlight
    inkLine(ctx, [[kneeX - 0.07, kneeY + 0.02], [kneeX + 0.08, kneeY - 0.01]], INK_SOFT, 0.024);
    inkLine(ctx, [[hipX - 0.08, hipY + 0.08], [kneeX - 0.07, kneeY - 0.06]], 'rgba(182, 194, 224, 0.26)', 0.02);
  }
  drawBoot(ctx, ankX, ankY, tilt, isBack, flash);
}

function drawClawHand(ctx, hx, hy, angle, scale, isBack, windup, flash, v) {
  ctx.save();
  ctx.translate(hx, hy);
  ctx.rotate(angle);
  ctx.scale(scale, scale);

  const [sL, sM, sS] = flashRamp(flash, ...(isBack ? v.skinBack : v.skin));
  const [cL, cM, cS] = flash
    ? flashRamp(true)
    : windup
      ? ['#f7999c', '#e04250', '#7e1a26']
      : isBack
        ? ['#bab3a0', '#8f8875', '#524d41']
        : [BONE_LIGHT, BONE_MID, BONE_DARK];

  const spread = windup ? 0.06 : 0;

  shadedPoly(ctx, [[0.08, -0.10], [0.34, -0.15 - spread], [0.16, -0.01]], cL, cM, cS, INK, 0.036);
  shadedPoly(ctx, [[0.11, -0.02], [0.40, 0.02], [0.12, 0.09]], cL, cM, cS, INK, 0.036);
  shadedPoly(ctx, [[0.06, 0.07], [0.29, 0.20 + spread], [0.02, 0.14]], cL, cM, cS, INK, 0.036);

  shadedPoly(
    ctx,
    [
      [-0.12, -0.10],
      [0.09, -0.12],
      [0.19, -0.01],
      [0.13, 0.13],
      [-0.08, 0.13],
    ],
    sL, sM, sS, INK, 0.044
  );

  if (!flash && !isBack) {
    inkLine(ctx, [[0.06, -0.08], [0.09, 0.08]], INK_SOFT, 0.022);
    inkLine(ctx, [[-0.06, -0.03], [0.04, -0.04]], 'rgba(235, 240, 222, 0.35)', 0.018);
  }
  ctx.restore();
}

/**
 * Draws a tailored tattered sleeve overlapping the forearm (replaces floating capsule look).
 */
function drawSleeve(ctx, sx, sy, ex, ey, wShoulder, wCuff, isBack, flash, v) {
  const [tL, tM, tS] = flashRamp(flash, ...(isBack ? v.tunicBack : v.tunic));
  const dx = ex - sx;
  const dy = ey - sy;
  const len = Math.hypot(dx, dy) || 0.001;
  const ux = dx / len;
  const uy = dy / len;
  const nx = -uy;
  const ny = ux;

  // Slightly notched ragged cuff
  const cuffPts = [
    [sx + nx * wShoulder - ux * 0.06, sy + ny * wShoulder - uy * 0.06],
    [ex + nx * wCuff + ux * 0.03, ey + ny * wCuff + uy * 0.03],
    [ex + nx * (wCuff * 0.32) - ux * 0.05, ey + ny * (wCuff * 0.32) - uy * 0.05],
    [ex - nx * (wCuff * 0.25) + ux * 0.04, ey - ny * (wCuff * 0.25) + uy * 0.04],
    [ex - nx * wCuff - ux * 0.02, ey - ny * wCuff - uy * 0.02],
    [sx - nx * wShoulder - ux * 0.05, sy - ny * wShoulder - uy * 0.05],
  ];

  // Open curved shoulder cap on front sleeve only (anchored naturally into torso silhouette)
  const minX = Math.min(sx, ex) - wShoulder;
  const minY = Math.min(sy, ey) - wShoulder;
  const maxX = Math.max(sx, ex) + wShoulder;
  const maxY = Math.max(sy, ey) + wShoulder;

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(cuffPts[0][0], cuffPts[0][1]);
      c.lineTo(cuffPts[1][0], cuffPts[1][1]);
      c.lineTo(cuffPts[2][0], cuffPts[2][1]);
      c.lineTo(cuffPts[3][0], cuffPts[3][1]);
      c.lineTo(cuffPts[4][0], cuffPts[4][1]);
      c.lineTo(cuffPts[5][0], cuffPts[5][1]);
      c.quadraticCurveTo(sx - ux * 0.14, sy - uy * 0.14, cuffPts[0][0], cuffPts[0][1]);
      c.closePath();
    },
    makeLinearGrad(ctx, minX, minY, maxX, maxY, tL, tM, tS),
    INK,
    isBack ? 0.044 : 0.048
  );

  if (!flash && !isBack) {
    // Cuff shadow rim + cloth fold + upper rim highlight
    inkLine(
      ctx,
      [
        [ex - nx * (wCuff * 0.82) - ux * 0.08, ey - ny * (wCuff * 0.82) - uy * 0.08],
        [ex + nx * (wCuff * 0.78) - ux * 0.06, ey + ny * (wCuff * 0.78) - uy * 0.06],
      ],
      INK_SOFT,
      0.024
    );
    inkLine(
      ctx,
      [
        [sx + dx * 0.22 - nx * (wShoulder * 0.45), sy + dy * 0.22 - ny * (wShoulder * 0.45)],
        [sx + dx * 0.72 - nx * (wCuff * 0.42), sy + dy * 0.72 - ny * (wCuff * 0.42)],
      ],
      'rgba(244, 232, 210, 0.26)',
      0.02
    );
  }
}

function drawBackArm(ctx, sx, sy, ex, ey, hx, hy, handAngle, windup, flash, v) {
  const [sL, sM, sS] = flashRamp(flash, ...v.skinBack);
  drawBentStrip(ctx, ex, ey, (ex + hx) * 0.5, (ey + hy) * 0.5, hx, hy, 0.095, 0.088, 0.076, sL, sM, sS, INK, 0.042, false);
  drawClawHand(ctx, hx, hy, handAngle, 0.88, true, windup, flash, v);
  drawSleeve(ctx, sx, sy, ex, ey, 0.145, 0.125, true, flash, v);
}

function drawFrontArm(ctx, sx, sy, ex, ey, hx, hy, handAngle, windup, flash, v) {
  const [sL, sM, sS] = flashRamp(flash, ...v.skin);
  drawBentStrip(ctx, ex, ey, (ex + hx) * 0.5, (ey + hy) * 0.5, hx, hy, 0.105, 0.094, 0.082, sL, sM, sS, INK, 0.044, false);

  // Variant v2: stained bone-cloth bandage wrap around the forearm
  if (v.wrap && !flash) {
    const mx = (ex + hx) * 0.52;
    const my = (ey + hy) * 0.52;
    const ang = Math.atan2(hy - ey, hx - ex);
    ctx.save();
    ctx.translate(mx, my);
    ctx.rotate(ang);
    shadedPoly(
      ctx,
      [[-0.14, -0.10], [0.13, -0.094], [0.14, 0.094], [-0.13, 0.10]],
      v.wrap[0], v.wrap[1], v.wrap[2], INK, 0.036
    );
    inkLine(ctx, [[-0.08, -0.09], [0.02, 0.094]], INK_SOFT, 0.022);
    inkLine(ctx, [[0.04, -0.088], [0.11, 0.084]], INK_SOFT, 0.02);
    ctx.restore();
  }

  drawClawHand(ctx, hx, hy, handAngle, 1.0, false, windup, flash, v);
  drawSleeve(ctx, sx, sy, ex, ey, 0.165, 0.138, false, flash, v);
}

function drawTorso(ctx, flash, v) {
  const [tL, tM, tS] = flashRamp(flash, ...v.tunic);
  const [sL, sM, sS] = flashRamp(flash, ...v.skin);

  // Organic hunched worker smock with jagged torn hem
  const traceTorso = (c) => {
    c.moveTo(-0.56, 0.36);
    c.quadraticCurveTo(-0.82, -0.02, -0.68, -0.44);
    c.quadraticCurveTo(-0.54, -0.72, -0.18, -0.68);
    c.lineTo(0.18, -0.58);
    c.quadraticCurveTo(0.32, -0.26, 0.34, 0.16);
    c.lineTo(0.40, 0.34);
    c.lineTo(0.22, 0.28);
    c.lineTo(0.12, 0.45);
    c.lineTo(-0.04, 0.32);
    c.lineTo(-0.20, 0.46);
    c.lineTo(-0.36, 0.31);
    c.closePath();
  };

  const torsoGrad = makeLinearGrad(ctx, -0.68, -0.68, 0.38, 0.44, tL, tM, tS);
  pathFillStroke(ctx, traceTorso, torsoGrad, INK, 0.052);

  if (!flash) {
    // Cool back/lower shadow plane for solid volume
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.56, 0.36);
        c.quadraticCurveTo(-0.78, 0.0, -0.65, -0.40);
        c.lineTo(-0.46, -0.46);
        c.quadraticCurveTo(-0.54, -0.04, -0.34, 0.28);
        c.lineTo(-0.36, 0.31);
        c.closePath();
      },
      'rgba(12, 16, 26, 0.26)',
      null,
      0
    );

    inkLine(
      ctx,
      [[-0.64, -0.32], [-0.54, -0.57], [-0.28, -0.64]],
      'rgba(242, 232, 210, 0.26)',
      0.024
    );
    inkLine(ctx, [[-0.36, -0.20], [-0.22, 0.24]], INK_SOFT, 0.026);
    inkLine(ctx, [[0.08, -0.14], [0.18, 0.22]], 'rgba(12, 16, 26, 0.40)', 0.022);
  }

  // Torn neckline revealing cadaveric neck & collarbone
  shadedPoly(
    ctx,
    [[-0.34, -0.65], [-0.08, -0.66], [0.14, -0.57], [-0.06, -0.34]],
    sL, sM, sS, INK, 0.042
  );
  if (!flash) {
    inkLine(ctx, [[-0.22, -0.55], [-0.06, -0.46]], 'rgba(232, 234, 216, 0.45)', 0.022);
    inkLine(ctx, [[-0.14, -0.42], [-0.02, -0.48]], INK_SOFT, 0.02);
  }

  // Variant-specific chest/shoulder gear (anchored cleanly to torso edges)
  if (v.accent === 'suspender') {
    const [stL, stM, stS] = flashRamp(flash, ...v.strap);
    // Diagonal leather suspender from shoulder down to hem
    shadedPoly(
      ctx,
      [[-0.48, -0.58], [-0.34, -0.61], [0.0, 0.34], [-0.14, 0.39]],
      stL, stM, stS, INK, 0.034
    );
    // Leather waist belt anchoring the suspender cleanly
    shadedPoly(
      ctx,
      [[-0.64, 0.08], [0.35, 0.11], [0.36, 0.21], [-0.60, 0.18]],
      stL, stM, stS, INK, 0.032
    );
    // Small hanging tool strap notch on left hip
    shadedPoly(
      ctx,
      [[-0.50, 0.17], [-0.34, 0.18], [-0.35, 0.36], [-0.51, 0.35]],
      stL, stM, stS, INK, 0.028
    );
    // Matte bronze belt buckle
    const [mL, mM, mS] = flashRamp(flash, ...v.metal);
    shadedPoly(
      ctx,
      [[-0.16, 0.06], [0.02, 0.07], [0.02, 0.21], [-0.16, 0.20]],
      mL, mM, mS, INK, 0.03
    );
    if (!flash) {
      poly(ctx, [[-0.11, 0.10], [-0.03, 0.10], [-0.03, 0.17], [-0.11, 0.17]], stS, null, 0);
      inkLine(ctx, [[-0.43, -0.45], [-0.14, 0.02]], 'rgba(220, 198, 166, 0.22)', 0.018);
    }
  } else if (v.accent === 'belt') {
    const [stL, stM, stS] = flashRamp(flash, ...v.strap);
    shadedPoly(
      ctx,
      [[-0.63, 0.02], [0.35, 0.06], [0.36, 0.19], [-0.60, 0.16]],
      stL, stM, stS, INK, 0.034
    );
    shadedPoly(
      ctx,
      [[-0.52, 0.14], [-0.30, 0.15], [-0.32, 0.34], [-0.50, 0.33]],
      stL, stM, stS, INK, 0.03
    );
    const [mL, mM, mS] = flashRamp(flash, ...v.metal);
    shadedPoly(
      ctx,
      [[0.04, 0.04], [0.22, 0.05], [0.22, 0.19], [0.04, 0.18]],
      mL, mM, mS, INK, 0.028
    );
    if (!flash) metalRivet(ctx, 0.13, 0.115, 0.024, '#dbe4ee');
  } else if (v.accent === 'apron') {
    const [stL, stM, stS] = flashRamp(flash, ...v.strap);
    shadedPoly(
      ctx,
      [[-0.18, -0.32], [0.26, -0.26], [0.36, 0.35], [-0.08, 0.33]],
      stL, stM, stS, INK, 0.034
    );
    shadedPoly(
      ctx,
      [[-0.60, -0.02], [0.33, 0.02], [0.34, 0.12], [-0.58, 0.08]],
      stL, stM, stS, INK, 0.03
    );
    if (!flash) {
      inkLine(ctx, [[-0.08, -0.22], [-0.02, -0.20]], BONE_MID, 0.018);
      inkLine(ctx, [[-0.06, -0.08], [0.0, -0.06]], BONE_MID, 0.018);
      inkLine(ctx, [[-0.02, 0.18], [0.04, 0.20]], BONE_MID, 0.018);
      inkLine(ctx, [[0.20, -0.20], [0.26, -0.18]], BONE_MID, 0.018);
    }
  } else if (v.accent === 'pauldron') {
    const [stL, stM, stS] = flashRamp(flash, ...v.strap);
    shadedPoly(
      ctx,
      [[-0.44, -0.60], [-0.04, -0.58], [0.10, -0.34], [-0.26, -0.22], [-0.48, -0.38]],
      stL, stM, stS, INK, 0.038
    );
    shadedPoly(
      ctx,
      [[-0.61, 0.04], [0.34, 0.06], [0.35, 0.16], [-0.59, 0.14]],
      stL, stM, stS, INK, 0.03
    );
    if (!flash) {
      metalRivet(ctx, -0.34, -0.44, 0.028, '#d4cbb3');
      metalRivet(ctx, -0.08, -0.40, 0.028, '#d4cbb3');
      inkLine(ctx, [[-0.36, -0.28], [-0.26, -0.34]], INK_SOFT, 0.02);
    }
  }
}

function drawHead(ctx, hx, hy, headRot, jawOpen, windup, flash, v) {
  ctx.save();
  ctx.translate(hx, hy);
  ctx.rotate(headRot);

  const [sL, sM, sS] = flashRamp(flash, ...v.skin);

  // Variant v3 trailing burial bandage tail
  if (v.headgear === 'bandage') {
    const [bL, bM, bS] = flashRamp(flash, ...v.bandage);
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.08, -0.42);
        c.quadraticCurveTo(-0.34, -0.36, -0.48, -0.18);
        c.lineTo(-0.40, -0.06);
        c.quadraticCurveTo(-0.24, -0.20, -0.05, -0.28);
        c.closePath();
      },
      makeLinearGrad(ctx, -0.46, -0.40, -0.05, -0.08, bL, bM, bS),
      INK,
      0.04
    );
  }

  // Dark mouth cavity + articulated lower jaw
  const jawY = jawOpen * 0.11;
  if (!flash) {
    poly(
      ctx,
      [[0.18, -0.03], [0.54, -0.01], [0.50, 0.17 + jawY], [0.16, 0.12 + jawY]],
      '#140e14',
      INK,
      0.03
    );
  }

  shadedPoly(
    ctx,
    [
      [0.14, 0.08 + jawY],
      [0.54, 0.10 + jawY],
      [0.48, 0.28 + jawY],
      [0.24, 0.26 + jawY],
      [0.06, 0.14 + jawY * 0.5],
    ],
    sL, sM, sS, INK, 0.048
  );

  const toothCol = flash ? '#ffffff' : BONE_LIGHT;
  poly(ctx, [[0.34, -0.01], [0.40, 0.065], [0.44, -0.01]], toothCol, INK, 0.02);
  poly(ctx, [[0.45, 0.0], [0.51, 0.075], [0.54, 0.0]], toothCol, INK, 0.02);
  poly(ctx, [[0.37, 0.11 + jawY], [0.42, 0.05 + jawY * 0.6], [0.46, 0.11 + jawY]], toothCol, INK, 0.018);

  // Sculpted cadaveric cranium with protruding brow ridge & sunken cheek
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.18, -0.22);
      c.quadraticCurveTo(-0.18, -0.58, 0.14, -0.60);
      c.quadraticCurveTo(0.46, -0.60, 0.58, -0.34);
      c.lineTo(0.62, -0.24);
      c.lineTo(0.55, -0.17);
      c.lineTo(0.60, -0.05);
      c.lineTo(0.54, 0.03);
      c.lineTo(0.24, 0.01);
      c.lineTo(-0.02, 0.11);
      c.quadraticCurveTo(-0.20, 0.02, -0.18, -0.22);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.14, -0.60, 0.56, 0.08, sL, sM, sS),
    INK,
    0.05
  );

  if (!flash) {
    poly(
      ctx,
      [[0.12, -0.10], [0.28, -0.09], [0.22, 0.04], [0.02, 0.05]],
      'rgba(18, 24, 22, 0.34)',
      null,
      0
    );
    inkLine(ctx, [[-0.08, -0.22], [-0.04, -0.12], [-0.10, -0.07]], INK_SOFT, 0.026);
    inkLine(ctx, [[0.24, -0.38], [0.50, -0.30]], INK_SOFT, 0.024);
    inkLine(ctx, [[0.0, -0.51], [0.24, -0.53]], 'rgba(235, 244, 222, 0.36)', 0.022);
  }

  if (!flash) {
    eyeSocketEmber(
      ctx,
      0.42,
      -0.23,
      windup ? 0.095 : 0.082,
      windup ? 0.068 : 0.058,
      0.16,
      windup ? '#ff3b4d' : '#d82d3f',
      '#ffd0c2'
    );
  } else {
    poly(ctx, [[0.34, -0.27], [0.50, -0.25], [0.49, -0.18], [0.34, -0.20]], '#ffffff', null, 0);
  }

  // Variant headgear
  if (v.headgear === 'hair' || v.headgear === 'patch_hair') {
    const [hL, hM, hS] = flashRamp(flash, ...(v.hair || ['#3a403a', '#242925', '#131614']));
    pathFillStroke(
      ctx,
      (c) => {
        if (v.headgear === 'hair') {
          // Sharp ragged undead hair tufts hugging the curved cranium
          c.moveTo(-0.18, -0.18);
          c.quadraticCurveTo(-0.26, -0.36, -0.22, -0.52);
          c.lineTo(-0.10, -0.49);
          c.lineTo(-0.08, -0.66);
          c.lineTo(0.06, -0.55);
          c.lineTo(0.18, -0.69);
          c.lineTo(0.28, -0.55);
          c.lineTo(0.42, -0.59);
          c.lineTo(0.36, -0.45);
          c.lineTo(0.48, -0.42);
          c.lineTo(0.30, -0.39);
          c.quadraticCurveTo(0.12, -0.44, -0.02, -0.30);
          c.lineTo(-0.11, -0.16);
          c.closePath();
        } else {
          // Sparse frayed back tufts (v2)
          c.moveTo(-0.18, -0.22);
          c.lineTo(-0.25, -0.46);
          c.lineTo(-0.10, -0.48);
          c.lineTo(-0.04, -0.65);
          c.lineTo(0.12, -0.52);
          c.lineTo(0.02, -0.42);
          c.lineTo(-0.08, -0.28);
          c.closePath();
        }
      },
      makeLinearGrad(ctx, -0.22, -0.68, 0.44, -0.20, hL, hM, hS),
      INK,
      0.038
    );
    if (!flash && v.headgear === 'hair') {
      inkLine(ctx, [[-0.04, -0.58], [0.02, -0.44]], 'rgba(130, 148, 134, 0.35)', 0.018);
      inkLine(ctx, [[0.18, -0.62], [0.16, -0.48]], 'rgba(130, 148, 134, 0.30)', 0.018);
    }
  } else if (v.headgear === 'helmet') {
    const [mL, mM, mS] = flashRamp(flash, ...v.helm);
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.20, -0.34);
        c.quadraticCurveTo(-0.14, -0.73, 0.22, -0.72);
        c.quadraticCurveTo(0.56, -0.68, 0.62, -0.36);
        c.closePath();
      },
      makeLinearGrad(ctx, -0.10, -0.72, 0.54, -0.34, mL, mM, mS),
      INK,
      0.046
    );
    shadedPoly(
      ctx,
      [[-0.26, -0.38], [0.68, -0.34], [0.64, -0.25], [-0.24, -0.29]],
      mL, mM, mS, INK, 0.042
    );
    if (!flash) {
      inkLine(ctx, [[0.30, -0.66], [0.24, -0.53], [0.34, -0.42]], INK, 0.03);
      inkLine(ctx, [[0.0, -0.62], [0.20, -0.64]], 'rgba(220, 232, 246, 0.55)', 0.022);
      metalRivet(ctx, -0.06, -0.33, 0.028, '#dce6f2');
      metalRivet(ctx, 0.48, -0.31, 0.028, '#dce6f2');
    }
  } else if (v.headgear === 'bandage') {
    const [bL, bM, bS] = flashRamp(flash, ...v.bandage);
    shadedPoly(
      ctx,
      [[-0.20, -0.32], [-0.10, -0.61], [0.28, -0.62], [0.56, -0.42], [0.55, -0.31], [-0.16, -0.28]],
      bL, bM, bS, INK, 0.044
    );
    if (!flash) {
      inkLine(ctx, [[-0.14, -0.44], [0.26, -0.52], [0.52, -0.38]], INK_SOFT, 0.026);
      inkLine(ctx, [[-0.02, -0.56], [0.38, -0.48]], INK_SOFT, 0.024);
      poly(ctx, [[0.06, -0.48], [0.18, -0.46], [0.14, -0.37], [0.04, -0.40]], 'rgba(130, 48, 42, 0.48)', null, 0);
    }
  }

  ctx.restore();
}

function drawStrikeSlash(ctx, flash) {
  // Tight, razor-sharp double claw-slash crescent
  const outerCol = flash ? '#ffffff' : '#e83a4d';
  const innerCol = flash ? '#ffffff' : '#ffe3db';

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(1.18, -0.52);
      c.quadraticCurveTo(1.64, -0.08, 1.24, 0.36);
      c.quadraticCurveTo(1.46, -0.08, 1.12, -0.44);
      c.closePath();
    },
    outerCol,
    INK,
    0.03
  );

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(1.22, -0.42);
      c.quadraticCurveTo(1.54, -0.08, 1.26, 0.24);
      c.quadraticCurveTo(1.42, -0.08, 1.19, -0.36);
      c.closePath();
    },
    innerCol,
    null,
    0
  );

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(1.08, -0.28);
      c.quadraticCurveTo(1.38, 0.04, 1.12, 0.34);
      c.quadraticCurveTo(1.26, 0.04, 1.05, -0.22);
      c.closePath();
    },
    outerCol,
    INK,
    0.022
  );
}

function drawParts(e, body, arms) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const v = VARIANTS[(e.variant || 0) % VARIANTS.length];
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const windup = !dead && e.combatState === 'WINDUP';
  const strike = !dead && e.combatState === 'STRIKE';

  const phase = dead ? 0 : fc * 0.16;
  const s = Math.sin(phase);
  const c = Math.cos(phase);
  const stride = dead ? 0.08 : s * 0.25;
  const liftA = dead ? 0 : Math.max(0, c) * 0.10;
  const liftB = dead ? 0 : Math.max(0, -c) * 0.10;
  const bob = dead ? 0 : Math.abs(s) * -0.08;
  const lean = strike ? 0.20 : windup ? -0.15 : s * 0.05;

  beginSkin(ctx, e);

  if (body) {
    // 1. Back leg (unified bent trousers + heavy boot)
    const bx = -0.30 - stride * 0.92;
    const by = 0.88 - liftB;
    const bKneeX = -0.22 - stride * 0.45 + 0.05;
    const bKneeY = 0.56 - liftB * 0.4;
    drawLeg(ctx, -0.18, 0.26, bKneeX, bKneeY, bx, by, stride * 0.25 - 0.04, true, flash, v);

    // 2. Back arm (when not attacking)
    if (arms && !windup && !strike) {
      drawBackArm(
        ctx,
        -0.12, -0.24 + bob,
        0.28, 0.10 + bob - s * 0.06,
        0.78, 0.06 + bob - s * 0.09,
        0.10 - s * 0.08,
        false,
        flash,
        v
      );
    }

    // 3. Front leg (unified bent trousers + heavy boot)
    const fx = -0.06 + stride;
    const fy = 0.90 - liftA;
    const fKneeX = -0.08 + stride * 0.58 + 0.07;
    const fKneeY = 0.56 - liftA * 0.4;
    drawLeg(ctx, -0.12, 0.26, fKneeX, fKneeY, fx, fy, -stride * 0.22 + 0.03, false, flash, v);

    // 4. Hunched torso + 5. Sculpted head
    ctx.save();
    ctx.translate(0, bob);
    ctx.rotate(lean);
    drawTorso(ctx, flash, v);
    drawHead(
      ctx,
      0.10,
      -0.54 + (dead ? 0.06 : c * 0.03),
      windup ? -0.12 : strike ? 0.14 : c * 0.05,
      windup ? 1.0 : strike ? 0.72 : 0.24 + Math.max(0, s) * 0.18,
      windup,
      flash,
      v
    );
    ctx.restore();
  } else {
    ctx.translate(0, bob);
  }

  // 6. Front arm & claws (plus attacking back arm)
  if (arms) {
    ctx.save();
    if (windup || strike) {
      ctx.rotate(getRelativeAimAngle(e.attackAngle ?? (e.facing === -1 ? Math.PI : 0), e.facing || 1));
    }

    if (windup) {
      drawBackArm(ctx, -0.18, -0.22 + bob, 0.16, 0.20 + bob, 0.58, 0.16 + bob, 0.24, true, flash, v);
      drawFrontArm(ctx, -0.16, -0.34 + bob, 0.14, -0.78 + bob, 0.52, -0.58 + bob, -0.32, true, flash, v);
    } else if (strike) {
      drawBackArm(ctx, -0.12, -0.24 + bob, 0.34, 0.12 + bob, 0.88, 0.10 + bob, 0.16, false, flash, v);
      drawFrontArm(ctx, -0.02, -0.30 + bob, 0.54, -0.14 + bob, 1.08, -0.10 + bob, 0.08, false, flash, v);
      drawStrikeSlash(ctx, flash);
    } else {
      const swayX = s * 0.08;
      const swayY = c * 0.07;
      drawFrontArm(
        ctx,
        -0.18, -0.34 + bob,
        0.34 + swayX * 0.4, -0.18 + bob + swayY * 0.6,
        0.86 + swayX, -0.22 + bob + swayY,
        dead ? 0.55 : 0.04 + swayY * 0.8,
        false,
        flash,
        v
      );
    }

    ctx.restore();
  }

  endSkin(ctx);
}

export const animationFrequency = 0.16;
const attacking = (e) => e.combatState === 'WINDUP' || e.combatState === 'STRIKE';

export function draw(e) {
  drawParts(e, true, true);
}

export function drawBody(e) {
  drawParts(e, true, !attacking(e));
}

export function drawLive(e) {
  if (attacking(e)) drawParts(e, false, true);
}
