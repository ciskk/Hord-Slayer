/**
 * love-app/tools/skins/minibosses/zombieAlpha.mjs
 * #4 — Zumbi Alfa (ZOMBIE_ALPHA) — MINIBOSS (Lote 1 Finale)
 * Neo-Arcane / Gothic Ink overhaul:
 * - Asymmetric 3/4 primordial undead colossus evolved from #1 ZOMBIE
 * - 3 beveled runic iron nails driven into the cranium (lore-faithful pheromone beacons)
 * - Inlaid emerald rune slits/veins/eye (normal) -> crimson (ENRAGED) -> dim (RECOVERY)
 * - Articulated roaring jaw with irregular jagged bone teeth & shadowed maroon tongue
 * - Riveted iron wrist shackles with dangling broken chain links & heavy iron-toed boots
 * - All 7 combat poses truly distinct (fixes legacy currentSkill baker bug!)
 *
 * Envelope guardrail: baseRadius=26, MB_CELL=256, prefScale=2.2308, max safe radius=2.06.
 * All pixels stay inside ~[-1.35..+1.72] x [-1.34..+1.04] so scaleFactor=2.2308 stays locked.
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

const SKIN = ['#6d9168', '#3c6348', '#193026'];
const SKIN_BACK = ['#4a664a', '#284233', '#11211b'];
const CLOTH = ['#615078', '#3c2f4f', '#1e172b'];
const CLOTH_BACK = ['#3c314d', '#221b2e', '#120e1a'];
const IRON = ['#8a95a6', '#555e6d', '#252a33'];
const IRON_DARK = ['#636c7a', '#3b424e', '#1b1f26'];
const BONE = [BONE_LIGHT, '#b0a894', '#5c564a'];
const GORE = ['#c9304a', '#8c1d31', '#420d18'];

function getRunePalette(enraged, recovery, flash) {
  if (flash) return { bright: '#ffffff', mid: '#eef6ff', dark: '#c8e5ff' };
  if (recovery) return { bright: '#668f78', mid: '#446b56', dark: '#21362c' };
  if (enraged) return { bright: '#ff96a3', mid: '#f22e48', dark: '#6e1020' };
  return { bright: '#b8ffd4', mid: '#38d97c', dark: '#145938' };
}

function drawBoot(ctx, ax, ay, tilt, isBack, flash) {
  ctx.save();
  ctx.translate(ax, ay);
  ctx.rotate(tilt);
  const [bL, bM, bS] = flash
    ? flashRamp(true)
    : isBack
      ? ['#2a2630', '#1a1720', '#0e0c12']
      : ['#443d4d', '#2a2433', '#14111a'];
  const [iL, iM, iS] = flashRamp(flash, ...(isBack ? IRON_DARK : IRON));

  // Heavy colossus burial boot with iron toe-cap
  shadedPoly(
    ctx,
    [[-0.17, -0.06], [0.12, -0.05], [0.16, 0.04], [0.28, 0.11], [0.26, 0.21], [-0.19, 0.21]],
    bL, bM, bS, INK, 0.042
  );
  // Iron toe-cap strap
  shadedPoly(
    ctx,
    [[0.10, 0.02], [0.26, 0.11], [0.25, 0.18], [0.08, 0.18]],
    iL, iM, iS, INK, 0.03
  );
  poly(ctx, [[-0.20, 0.165], [0.26, 0.165], [0.25, 0.22], [-0.19, 0.22]], flash ? '#d8ecff' : '#0f0d14', INK, 0.032);
  ctx.restore();
}

function drawLeg(ctx, hipX, hipY, kneeX, kneeY, ankX, ankY, tilt, isBack, flash) {
  const [cL, cM, cS] = flashRamp(flash, ...(isBack ? CLOTH_BACK : CLOTH));
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(hipX - 0.18, hipY - 0.06);
      c.lineTo(hipX + 0.18, hipY - 0.04);
      c.lineTo(kneeX + 0.17, kneeY);
      c.lineTo(ankX + 0.15, ankY - 0.02);
      // Slightly ragged trouser hem over boot
      c.lineTo(ankX + 0.05, ankY + 0.03);
      c.lineTo(ankX - 0.05, ankY - 0.02);
      c.lineTo(ankX - 0.16, ankY + 0.02);
      c.lineTo(kneeX - 0.18, kneeY + 0.03);
      c.closePath();
    },
    makeLinearGrad(ctx, hipX - 0.18, hipY, ankX + 0.16, ankY, cL, cM, cS),
    INK,
    isBack ? 0.042 : 0.046
  );
  if (!flash && !isBack) {
    inkLine(ctx, [[kneeX - 0.09, kneeY + 0.01], [kneeX + 0.09, kneeY - 0.02]], INK_SOFT, 0.022);
    inkLine(ctx, [[hipX - 0.10, hipY + 0.08], [kneeX - 0.10, kneeY - 0.05]], 'rgba(205, 192, 224, 0.25)', 0.018);
  }
  drawBoot(ctx, ankX, ankY, tilt, isBack, flash);
}

function drawChainLinks(ctx, x, y, angle, count, isBack, flash) {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);
  const [iL, iM, iS] = flashRamp(flash, ...(isBack ? IRON_DARK : IRON));
  for (let i = 0; i < count; i++) {
    const oy = i * 0.11;
    shadedPoly(
      ctx,
      [[-0.048, oy], [0.048, oy], [0.056, oy + 0.11], [-0.056, oy + 0.11]],
      iL, iM, iS, INK, 0.026
    );
    if (!flash) {
      poly(ctx, [[-0.018, oy + 0.028], [0.018, oy + 0.028], [0.02, oy + 0.08], [-0.02, oy + 0.08]], INK, null, 0);
    }
  }
  ctx.restore();
}

function drawColossusFist(ctx, hx, hy, angle, scale, isBack, enraged, recovery, flash) {
  ctx.save();
  ctx.translate(hx, hy);
  ctx.rotate(angle);
  ctx.scale(scale, scale);

  const [sL, sM, sS] = flashRamp(flash, ...(isBack ? SKIN_BACK : SKIN));
  const [bL, bM, bS] = flashRamp(flash, ...(isBack ? ['#a69f8d', '#756e5f', '#3c3830'] : BONE));
  const [iL, iM, iS] = flashRamp(flash, ...(isBack ? IRON_DARK : IRON));

  // Heavy cracked bone claws extending from broad knuckles
  shadedPoly(ctx, [[0.10, -0.14], [0.39, -0.16], [0.19, -0.02]], bL, bM, bS, INK, 0.03);
  shadedPoly(ctx, [[0.14, -0.02], [0.46, 0.04], [0.14, 0.12]], bL, bM, bS, INK, 0.032);
  shadedPoly(ctx, [[0.06, 0.10], [0.35, 0.24], [0.0, 0.19]], bL, bM, bS, INK, 0.03);

  // Monumental fist/knuckle block
  shadedPoly(
    ctx,
    [[-0.14, -0.14], [0.14, -0.17], [0.24, -0.01], [0.16, 0.19], [-0.12, 0.19]],
    sL, sM, sS, INK, 0.044
  );

  // Heavy riveted iron wrist shackle
  shadedPoly(
    ctx,
    [[-0.22, -0.16], [-0.05, -0.17], [-0.03, 0.19], [-0.21, 0.18]],
    iL, iM, iS, INK, 0.036
  );
  if (!flash) {
    metalRivet(ctx, -0.13, -0.09, 0.024, '#dbe4f0');
    metalRivet(ctx, -0.12, 0.10, 0.024, '#dbe4f0');
    // Subtle knuckle crease
    inkLine(ctx, [[0.09, -0.10], [0.12, 0.12]], INK_SOFT, 0.022);
    // Faint rune tint on shackle seam during rage
    if (enraged && !recovery) {
      inkLine(ctx, [[-0.04, -0.12], [-0.04, 0.13]], '#ff425a', 0.02);
    }
  }
  ctx.restore();
}

function drawColossusArm(ctx, shX, shY, elX, elY, hx, hy, fistAngle, chainAngle, isBack, enraged, recovery, flash) {
  const [sL, sM, sS] = flashRamp(flash, ...(isBack ? SKIN_BACK : SKIN));
  const rune = getRunePalette(enraged, recovery, flash);

  // Bulging muscular deltoid cap -> bent elbow -> massive forearm
  const midX = (shX + elX) * 0.5;
  const midY = (shY + elY) * 0.5;
  const fMidX = (elX + hx) * 0.5;
  const fMidY = (elY + hy) * 0.5;
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(shX - 0.16, shY - 0.08);
      c.quadraticCurveTo(shX - 0.02, shY - 0.28, shX + 0.18, shY - 0.16);
      c.quadraticCurveTo(midX + 0.20, midY - 0.14, elX + 0.20, elY - 0.06);
      c.lineTo(fMidX + 0.18, fMidY - 0.08);
      c.lineTo(hx + 0.12, hy - 0.12);
      c.lineTo(hx - 0.14, hy + 0.12);
      c.lineTo(fMidX - 0.16, fMidY + 0.14);
      c.quadraticCurveTo(elX - 0.20, elY + 0.12, shX - 0.22, shY + 0.10);
      c.quadraticCurveTo(shX - 0.24, shY - 0.02, shX - 0.16, shY - 0.08);
      c.closePath();
    },
    makeLinearGrad(ctx, shX - 0.22, shY - 0.24, hx + 0.14, hy + 0.14, sL, sM, sS),
    INK,
    isBack ? 0.042 : 0.048
  );

  if (!flash && !isBack) {
    // Deltoid muscle highlight + runic shoulder vein scar
    inkLine(ctx, [[shX - 0.10, shY - 0.10], [midX + 0.06, midY - 0.10]], 'rgba(182, 214, 174, 0.30)', 0.022);
    inkLine(ctx, [[shX - 0.04, shY - 0.02], [elX + 0.02, elY - 0.02], [fMidX + 0.02, fMidY + 0.02]], rune.dark, 0.044);
    inkLine(ctx, [[shX - 0.04, shY - 0.02], [elX + 0.02, elY - 0.02], [fMidX + 0.02, fMidY + 0.02]], rune.mid, 0.02);
    inkLine(ctx, [[elX - 0.10, elY + 0.04], [elX + 0.08, elY - 0.02]], INK_SOFT, 0.022);
  }

  // Broken chain links dangling from the wrist shackle
  if (chainAngle !== null) {
    const cx = hx - Math.cos(fistAngle) * 0.14;
    const cy = hy + Math.sin(Math.abs(fistAngle)) * 0.04 + 0.12;
    drawChainLinks(ctx, cx, cy, chainAngle, isBack ? 1 : 2, isBack, flash);
  }

  drawColossusFist(ctx, hx, hy, fistAngle, isBack ? 0.90 : 1.04, isBack, enraged, recovery, flash);
}

function drawTorso(ctx, enraged, recovery, flash) {
  const [sL, sM, sS] = flashRamp(flash, ...SKIN);
  const [cL, cM, cS] = flashRamp(flash, ...CLOTH);
  const [iL, iM, iS] = flashRamp(flash, ...IRON);
  const rune = getRunePalette(enraged, recovery, flash);

  // Monumental asymmetric barrel-chested hunchback
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.62, 0.36);
      c.quadraticCurveTo(-0.92, -0.10, -0.78, -0.54);
      c.quadraticCurveTo(-0.56, -0.84, -0.14, -0.82);
      c.lineTo(0.28, -0.68);
      c.quadraticCurveTo(0.58, -0.44, 0.56, 0.02);
      c.quadraticCurveTo(0.48, 0.34, 0.30, 0.42);
      c.lineTo(-0.62, 0.36);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.74, -0.80, 0.52, 0.42, sL, sM, sS),
    INK,
    0.05
  );

  if (!flash) {
    // Cool sculpted underside/back shadow plane
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.62, 0.34);
        c.quadraticCurveTo(-0.88, -0.06, -0.74, -0.48);
        c.lineTo(-0.48, -0.54);
        c.quadraticCurveTo(-0.54, -0.02, -0.22, 0.32);
        c.closePath();
      },
      'rgba(10, 18, 22, 0.30)',
      null,
      0
    );

    // Pectoral & rib/abdomen muscular carving
    inkLine(ctx, [[-0.20, -0.32], [0.24, -0.24], [0.44, -0.32]], INK_SOFT, 0.026);
    inkLine(ctx, [[-0.36, -0.04], [0.06, 0.02], [0.32, -0.04]], 'rgba(12, 16, 26, 0.38)', 0.022);
    inkLine(ctx, [[-0.68, -0.42], [-0.52, -0.70], [-0.18, -0.76]], 'rgba(196, 224, 186, 0.28)', 0.022);

    // Contained glowing runic pheromone fissure veins on shoulder/chest
    inkLine(ctx, [[-0.44, -0.56], [-0.30, -0.36], [-0.38, -0.10], [-0.24, 0.08]], rune.dark, 0.068);
    inkLine(ctx, [[-0.44, -0.56], [-0.30, -0.36], [-0.38, -0.10], [-0.24, 0.08]], rune.mid, 0.032);
    inkLine(ctx, [[-0.30, -0.36], [-0.12, -0.28]], rune.mid, 0.022);
    if (enraged && !recovery) {
      inkLine(ctx, [[0.14, -0.48], [0.22, -0.28], [0.16, -0.10]], rune.dark, 0.052);
      inkLine(ctx, [[0.14, -0.48], [0.22, -0.28], [0.16, -0.10]], rune.bright, 0.022);
    }
  }

  // Heavy tattered slate-purple burial waist sash & loincloth
  shadedPoly(
    ctx,
    [[-0.66, 0.14], [0.40, 0.18], [0.42, 0.34], [-0.62, 0.32]],
    cL, cM, cS, INK, 0.038
  );
  // Hanging torn cloth flap
  shadedPoly(
    ctx,
    [[-0.18, 0.28], [0.14, 0.30], [0.10, 0.56], [-0.04, 0.46], [-0.16, 0.58]],
    cL, cM, cS, INK, 0.034
  );
  // Riveted iron waist belt buckle
  shadedPoly(
    ctx,
    [[-0.08, 0.15], [0.16, 0.16], [0.16, 0.32], [-0.08, 0.31]],
    iL, iM, iS, INK, 0.032
  );
  if (!flash) {
    poly(ctx, [[-0.02, 0.20], [0.10, 0.20], [0.10, 0.27], [-0.02, 0.27]], cS, null, 0);
  }
}

function drawRunicNail(ctx, bx, by, tipX, tipY, width, enraged, recovery, flash) {
  const dx = tipX - bx;
  const dy = tipY - by;
  const len = Math.hypot(dx, dy) || 0.001;
  const ux = dx / len;
  const uy = dy / len;
  const nx = -uy;
  const ny = ux;
  const [iL, iM, iS] = flashRamp(flash, ...IRON);
  const rune = getRunePalette(enraged, recovery, flash);

  // Dark-crimson entry scar on skull surface
  if (!flash) {
    ctx.beginPath();
    ctx.ellipse(bx, by, width * 1.35, width * 0.65, Math.atan2(dy, dx) + Math.PI * 0.5, 0, Math.PI * 2);
    ctx.fillStyle = '#5a1624';
    ctx.fill();
  }

  // Beveled iron spike shaft
  shadedPoly(
    ctx,
    [
      [bx - nx * width * 0.85, by - ny * width * 0.85],
      [tipX - ux * 0.06 - nx * width * 0.72, tipY - uy * 0.06 - ny * width * 0.72],
      [tipX - ux * 0.06 + nx * width * 0.72, tipY - uy * 0.06 + ny * width * 0.72],
      [bx + nx * width * 0.85, by + ny * width * 0.85],
    ],
    iL, iM, iS, INK, 0.03
  );

  // Flat forged iron nail head
  shadedPoly(
    ctx,
    [
      [tipX - ux * 0.07 - nx * width * 1.45, tipY - uy * 0.07 - ny * width * 1.45],
      [tipX - nx * width * 1.35, tipY - ny * width * 1.35],
      [tipX + nx * width * 1.35, tipY + ny * width * 1.35],
      [tipX - ux * 0.07 + nx * width * 1.45, tipY - uy * 0.07 + ny * width * 1.45],
    ],
    iL, iM, iS, INK, 0.028
  );

  // Crisp inlaid glowing rune slit (zero blurry halo!)
  if (!flash) {
    inkLine(
      ctx,
      [
        [bx + ux * len * 0.20, by + uy * len * 0.20],
        [bx + ux * len * 0.74, by + uy * len * 0.74],
      ],
      rune.bright,
      width * 0.56
    );
    inkLine(
      ctx,
      [
        [bx + ux * len * 0.26, by + uy * len * 0.26],
        [bx + ux * len * 0.68, by + uy * len * 0.68],
      ],
      '#ffffff',
      width * 0.16
    );
  }
}

function drawHead(ctx, hx, hy, headRot, jawOpen, enraged, recovery, windup, flash) {
  ctx.save();
  ctx.translate(hx, hy);
  ctx.rotate(headRot);

  const [sL, sM, sS] = flashRamp(flash, ...SKIN);
  const [bL, bM, bS] = flashRamp(flash, ...BONE);
  const [gL, gM, gS] = flashRamp(flash, ...GORE);
  const rune = getRunePalette(enraged, recovery, flash);
  const jawY = jawOpen * 0.17;

  // 1. Crown of 3 heavy beveled runic iron nails driven into the cranium
  drawRunicNail(ctx, -0.14, -0.34, -0.30, -0.76, 0.056, enraged, recovery, flash);
  drawRunicNail(ctx, 0.06, -0.42, 0.04, -0.88, 0.064, enraged, recovery, flash);
  drawRunicNail(ctx, 0.28, -0.36, 0.36, -0.72, 0.052, enraged, recovery, flash);

  // 2. Dark roaring mouth cavity + shadowed tongue
  if (!flash) {
    poly(
      ctx,
      [[0.08, -0.02], [0.56, -0.02], [0.52, 0.18 + jawY], [0.06, 0.16 + jawY]],
      '#140b12',
      INK,
      0.03
    );
    if (jawOpen > 0.35) {
      pathFillStroke(
        ctx,
        (c) => {
          c.moveTo(0.14, 0.14 + jawY * 0.6);
          c.quadraticCurveTo(0.36, 0.04 + jawY * 0.7, 0.50, 0.14 + jawY * 0.8);
          c.lineTo(0.16, 0.19 + jawY * 0.7);
          c.closePath();
        },
        makeLinearGrad(ctx, 0.16, 0.06 + jawY * 0.6, 0.48, 0.18 + jawY * 0.8, gL, gM, gS),
        INK,
        0.02
      );
    }
  }

  // 3. Lower massive articulated jaw
  shadedPoly(
    ctx,
    [[0.02, 0.08 + jawY], [0.58, 0.10 + jawY], [0.50, 0.29 + jawY], [0.16, 0.27 + jawY], [-0.04, 0.14 + jawY * 0.5]],
    sL, sM, sS, INK, 0.046
  );

  // Irregular jagged bone teeth & fangs (replaces flat white trapezoid!)
  shadedPoly(ctx, [[0.18, -0.01], [0.24, 0.09], [0.30, -0.01]], bL, bM, bS, INK, 0.02);
  shadedPoly(ctx, [[0.33, -0.01], [0.40, 0.12], [0.46, -0.01]], bL, bM, bS, INK, 0.02);
  shadedPoly(ctx, [[0.48, 0.0], [0.54, 0.10], [0.57, 0.0]], bL, bM, bS, INK, 0.018);
  shadedPoly(ctx, [[0.24, 0.11 + jawY], [0.30, 0.02 + jawY * 0.6], [0.35, 0.11 + jawY]], bL, bM, bS, INK, 0.018);
  shadedPoly(ctx, [[0.42, 0.11 + jawY], [0.49, 0.0 + jawY * 0.5], [0.53, 0.11 + jawY]], bL, bM, bS, INK, 0.018);

  // 4. Heavy brutish skull
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.26, -0.14);
      c.quadraticCurveTo(-0.26, -0.48, 0.08, -0.48);
      c.quadraticCurveTo(0.40, -0.48, 0.56, -0.26);
      c.lineTo(0.61, -0.17);
      c.lineTo(0.55, -0.10);
      c.lineTo(0.58, 0.0);
      c.lineTo(0.52, 0.04);
      c.lineTo(0.14, 0.03);
      c.lineTo(-0.08, 0.12);
      c.quadraticCurveTo(-0.28, 0.04, -0.26, -0.14);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.18, -0.48, 0.56, 0.08, sL, sM, sS),
    INK,
    0.048
  );

  if (!flash) {
    // Dark-crimson entry collars right on top of the cranium where the 3 runic nails pierce!
    for (const [nx, ny, na] of [[-0.14, -0.35, -0.36], [0.06, -0.43, -0.05], [0.28, -0.37, 0.24]]) {
      ctx.save();
      ctx.translate(nx, ny);
      ctx.rotate(na);
      ctx.beginPath();
      ctx.ellipse(0, 0, 0.072, 0.032, 0, 0, Math.PI * 2);
      ctx.fillStyle = '#5a1624';
      ctx.fill();
      ctx.strokeStyle = INK;
      ctx.lineWidth = 0.02;
      ctx.stroke();
      ctx.restore();
    }
    // Cheek scar & furrowed brow
    poly(ctx, [[0.04, -0.09], [0.22, -0.07], [0.16, 0.04], [-0.04, 0.05]], 'rgba(14, 24, 20, 0.36)', null, 0);
    inkLine(ctx, [[0.18, -0.32], [0.49, -0.23]], INK_SOFT, 0.026);
    inkLine(ctx, [[-0.08, -0.36], [0.18, -0.40]], 'rgba(202, 228, 194, 0.32)', 0.02);
    inkLine(ctx, [[-0.06, -0.18], [0.06, -0.08]], 'rgba(128, 30, 44, 0.5)', 0.022);

    // Fierce recessed eye socket with contained runic ember
    eyeSocketEmber(
      ctx,
      0.38,
      -0.17,
      windup || enraged ? 0.092 : 0.08,
      windup || enraged ? 0.066 : 0.056,
      0.16,
      rune.mid,
      rune.bright
    );
  } else {
    poly(ctx, [[0.30, -0.21], [0.46, -0.19], [0.45, -0.12], [0.30, -0.14]], '#ffffff', null, 0);
  }

  ctx.restore();
}

function drawStrikeSlash(ctx, enraged, flash) {
  const outerCol = flash ? '#ffffff' : enraged ? '#f02e48' : '#32d978';
  const innerCol = flash ? '#ffffff' : enraged ? '#ffe0db' : '#dcffe9';
  const span = enraged ? 1.08 : 0.96;

  ctx.save();
  ctx.scale(span, span);

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.86, -0.82);
      c.quadraticCurveTo(1.60, -0.08, 1.02, 0.66);
      c.quadraticCurveTo(1.36, -0.08, 0.78, -0.68);
      c.closePath();
    },
    outerCol,
    INK,
    0.032
  );

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.92, -0.66);
      c.quadraticCurveTo(1.48, -0.08, 1.04, 0.50);
      c.quadraticCurveTo(1.30, -0.08, 0.88, -0.56);
      c.closePath();
    },
    innerCol,
    null,
    0
  );

  // Secondary lower claw trail
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.74, -0.46);
      c.quadraticCurveTo(1.30, 0.12, 0.86, 0.66);
      c.quadraticCurveTo(1.12, 0.12, 0.70, -0.38);
      c.closePath();
    },
    outerCol,
    INK,
    0.022
  );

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

  const phase = dead ? 0 : fc * 0.11;
  const s = Math.sin(phase);
  const c = Math.cos(phase);
  const stride = dead || recovery || windup || strike ? 0 : c * 0.24;
  const liftA = dead || recovery || windup || strike ? 0 : Math.max(0, s) * 0.08;
  const liftB = dead || recovery || windup || strike ? 0 : Math.max(0, -s) * 0.08;
  const bob = dead ? 0 : recovery ? 0.12 : windup ? -0.04 : Math.abs(c) * -0.05;
  const lean = strike ? 0.18 : windup ? -0.16 : recovery ? 0.12 : enraged ? 0.06 : c * 0.035;

  beginSkin(ctx, e);

  if (enraged && !strike) {
    ctx.scale(1.03, 1.03);
  }

  // 1. Back leg (recessed slate-purple + heavy boot)
  drawLeg(
    ctx,
    -0.36, 0.24 + bob * 0.4,
    -0.44 - stride * 0.45, 0.54 - liftB * 0.4,
    -0.48 - stride * 0.85, 0.78 - liftB,
    stride * 0.2 - 0.04,
    true,
    flash
  );

  // 2. Back colossal arm (recessed, asymmetric!)
  if (windup) {
    drawColossusArm(ctx, 0.26, -0.34 + bob, 0.54, -0.78 + bob, 0.74, -1.04 + bob, -1.1, 0.25, true, enraged, false, flash);
  } else if (strike) {
    drawColossusArm(ctx, 0.28, -0.26 + bob, 0.62, -0.12 + bob, 0.96, 0.06 + bob, 0.18, -0.18, true, enraged, false, flash);
  } else if (recovery) {
    drawColossusArm(ctx, 0.24, -0.18 + bob, 0.46, 0.22 + bob, 0.58, 0.58 + bob, 1.15, 0.05, true, false, true, flash);
  } else {
    drawColossusArm(
      ctx,
      0.24, -0.24 + bob,
      0.56 - stride * 0.25, 0.06 + bob,
      0.72 - stride * 0.55, 0.36 + bob - liftA * 0.4,
      0.42 - c * 0.12,
      0.08 + s * 0.14,
      true,
      enraged,
      false,
      flash
    );
  }

  // 3. Front leg (lit slate-purple + heavy boot)
  drawLeg(
    ctx,
    0.08, 0.28 + bob * 0.4,
    0.16 + stride * 0.5, 0.56 - liftA * 0.4,
    0.18 + stride * 0.9, 0.80 - liftA,
    -stride * 0.18 + 0.04,
    false,
    flash
  );

  // 4. Monumental Torso + 5. Skull with 3 Runic Nails
  ctx.save();
  ctx.translate(0, bob);
  ctx.rotate(lean);

  drawTorso(ctx, enraged, recovery, flash);

  const jawOpen = windup ? 1.0 : strike ? 0.78 : recovery ? 0.20 : enraged ? 0.72 : 0.28 + Math.max(0, s) * 0.16;
  drawHead(
    ctx,
    0.20 + (strike ? 0.06 : 0),
    -0.44 + (recovery ? 0.12 : windup ? -0.05 : s * 0.025),
    windup ? -0.20 : strike ? 0.14 : recovery ? 0.22 : enraged ? 0.06 : s * 0.04,
    jawOpen,
    enraged,
    recovery,
    windup,
    flash
  );

  ctx.restore();

  // 6. Massive Front Colossus Arm & Broken Wrist Shackle
  if (windup) {
    // Hoists high overhead ready to crush!
    drawColossusArm(ctx, -0.34, -0.30 + bob, -0.52, -0.78 + bob, -0.18, -1.06 + bob, -0.95, 0.35, false, enraged, false, flash);
  } else if (strike) {
    // Explosive smashing lunge + hand-inked double runic slash crescent
    drawColossusArm(ctx, -0.14, -0.22 + bob, 0.34, -0.06 + bob, 0.88, -0.02 + bob, 0.08, -0.35, false, enraged, false, flash);
    drawStrikeSlash(ctx, enraged, flash);
  } else if (recovery) {
    // Heavy limp arm drooping low (punish window!)
    drawColossusArm(ctx, -0.34, -0.14 + bob, -0.44, 0.28 + bob, -0.32, 0.68 + bob, 1.32, 0.02, false, false, true, flash);
  } else {
    drawColossusArm(
      ctx,
      -0.34, -0.22 + bob,
      -0.52 + stride * 0.3, 0.12 + bob,
      -0.28 + stride * 0.65, 0.44 + bob - liftB * 0.4,
      enraged ? 0.22 : 0.48 + c * 0.12,
      -0.06 - s * 0.16,
      false,
      enraged,
      false,
      flash
    );
  }

  endSkin(ctx);
}

export const animationFrequency = 0.11;
export function draw(e) {
  drawParts(e);
}
export function drawBody(e) {
  drawParts(e);
}
export function drawLive() {}
