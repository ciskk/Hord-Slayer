/**
 * love-app/tools/skins/enemies/graveGorgon.mjs
 * #3 — Carniçal Necrófago (GRAVE_GORGON)
 * Neo-Arcane / Gothic Ink overhaul:
 * - Brutal knuckle-walking carrion beast in cold slate-blue cadaveric flesh
 * - 4 curved weathered bone dorsal spines erupting from dark-crimson torn sockets
 * - Heavy sculpted skull in 3/4 profile with brow ridge, crimson ember eye,
 *   and enormous hinged jaw filled with asymmetric fangs & shadowed crimson tongue
 * - Muscular front shoulder/forearm/clawed paw clearly separated from the jaw
 * - Real alternating quadruped gait (6 combat / 4 Bestiary HD frames)
 * - Brand-new dramatic WINDUP (roaring wide maw + raised claw) and
 *   STRIKE (snapping lunge + curved double crimson/bone rending slash)
 *
 * Envelope guardrail: baseRadius=17, prefScale=2.2353, keep all pixels strictly within
 * ~[-1.30..+1.70] x [-1.32..+1.16] radius units so scaleFactor=2.2353 stays locked.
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
  makeLinearGrad,
  flashRamp,
} from '../skinStyle.mjs';

const FLESH = ['#8596b0', '#56667f', '#283346'];
const FLESH_BACK = ['#5c6a80', '#3a4659', '#1b2330'];
const FLESH_DEEP = ['#3c485d', '#242d3d', '#141a26'];
const GORE = ['#d9344f', '#9e1f34', '#4a0f1c'];
const BONE = [BONE_LIGHT, '#b8b09b', '#696255'];
const CLAW = ['#d4ccb8', '#968d7b', '#423c36'];

function drawSpineSocket(ctx, bx, by, baseW, angle, flash) {
  if (flash) return;
  ctx.save();
  ctx.translate(bx, by);
  ctx.rotate(angle);
  // Torn dark-crimson skin collar painted OVER the ridge where bone erupts
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-baseW * 1.15, 0.04);
      c.quadraticCurveTo(-baseW * 0.5, -0.09, 0, -0.03);
      c.quadraticCurveTo(baseW * 0.55, -0.08, baseW * 1.15, 0.05);
      c.quadraticCurveTo(0, 0.14, -baseW * 1.15, 0.04);
      c.closePath();
    },
    '#661728',
    INK,
    0.026
  );
  ctx.restore();
}

function drawBoneSpine(ctx, bx, by, tipX, tipY, baseW, flash) {
  const dx = tipX - bx;
  const dy = tipY - by;
  const len = Math.hypot(dx, dy) || 0.001;
  const nx = -dy / len;
  const ny = dx / len;
  const midX = (bx + tipX) * 0.5 - nx * (baseW * 0.42);
  const midY = (by + tipY) * 0.5 - ny * (baseW * 0.42);

  // Dark-crimson torn-skin socket at root
  if (!flash) {
    ctx.beginPath();
    ctx.ellipse(bx, by + 0.02, baseW * 1.15, baseW * 0.55, Math.atan2(dy, dx) + Math.PI * 0.5, 0, Math.PI * 2);
    ctx.fillStyle = '#5c1424';
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.028;
    ctx.stroke();
  }

  // Curved weathered bone spike
  const [bL, bM, bS] = flashRamp(flash, ...BONE);
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(bx - nx * baseW, by - ny * baseW);
      c.quadraticCurveTo(midX - nx * baseW * 0.35, midY - ny * baseW * 0.35, tipX, tipY);
      c.quadraticCurveTo(midX + nx * baseW * 0.55, midY + ny * baseW * 0.55, bx + nx * baseW, by + ny * baseW);
      c.closePath();
    },
    makeLinearGrad(ctx, bx - baseW, tipY, bx + baseW, by, bL, bM, bS),
    INK,
    0.04
  );

  // Dried crimson root stain + bone ridge crease
  if (!flash) {
    inkLine(ctx, [[bx - nx * baseW * 0.2, by - ny * baseW * 0.2], [midX + nx * 0.02, midY]], 'rgba(92, 82, 70, 0.42)', 0.018);
    poly(
      ctx,
      [[bx - nx * baseW * 0.72, by - ny * baseW * 0.72], [bx + nx * baseW * 0.72, by + ny * baseW * 0.72], [bx + dx * 0.22, by + dy * 0.22]],
      'rgba(128, 24, 42, 0.38)',
      null,
      0
    );
  }
}

function drawPawClaws(ctx, px, py, rot, scale, isBack, flash) {
  ctx.save();
  ctx.translate(px, py);
  ctx.rotate(rot);
  ctx.scale(scale, scale);
  const [cL, cM, cS] = flashRamp(flash, ...(isBack ? ['#9e9584', '#6e665a', '#35302a'] : CLAW));

  // Three curved heavy grave-digging claws
  shadedPoly(ctx, [[-0.02, -0.05], [0.22, -0.08], [0.30, 0.06], [0.06, 0.05]], cL, cM, cS, INK, 0.032);
  shadedPoly(ctx, [[0.02, 0.02], [0.27, 0.04], [0.33, 0.16], [0.05, 0.11]], cL, cM, cS, INK, 0.032);
  shadedPoly(ctx, [[-0.08, 0.06], [0.14, 0.10], [0.19, 0.20], [-0.06, 0.16]], cL, cM, cS, INK, 0.03);
  ctx.restore();
}

function drawHindLeg(ctx, hipX, hipY, kneeX, kneeY, pawX, pawY, isBack, flash) {
  const [fL, fM, fS] = flashRamp(flash, ...(isBack ? FLESH_BACK : FLESH));
  // Heavy hunched haunch -> bent hock -> shin -> paw
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(hipX - 0.18, hipY - 0.14);
      c.quadraticCurveTo(hipX + 0.18, hipY - 0.10, kneeX + 0.15, kneeY - 0.04);
      c.lineTo(pawX + 0.16, pawY - 0.03);
      c.lineTo(pawX + 0.22, pawY + 0.11);
      c.lineTo(pawX - 0.16, pawY + 0.12);
      c.lineTo(pawX - 0.13, pawY - 0.06);
      c.lineTo(kneeX - 0.15, kneeY + 0.06);
      c.quadraticCurveTo(hipX - 0.24, hipY + 0.18, hipX - 0.18, hipY - 0.14);
      c.closePath();
    },
    makeLinearGrad(ctx, hipX - 0.20, hipY - 0.12, pawX + 0.18, pawY + 0.12, fL, fM, fS),
    INK,
    isBack ? 0.044 : 0.048
  );
  if (!flash && !isBack) {
    inkLine(ctx, [[hipX - 0.02, hipY + 0.08], [kneeX + 0.04, kneeY]], INK_SOFT, 0.022);
    inkLine(ctx, [[hipX - 0.14, hipY + 0.06], [kneeX - 0.10, kneeY - 0.02]], 'rgba(205, 218, 238, 0.28)', 0.018);
  }
  drawPawClaws(ctx, pawX + 0.12, pawY + 0.02, 0.06, isBack ? 0.72 : 0.84, isBack, flash);
}

function drawForeArm(ctx, shX, shY, elX, elY, pawX, pawY, clawRot, isBack, flash) {
  const [fL, fM, fS] = flashRamp(flash, ...(isBack ? FLESH_BACK : FLESH));
  const [sL, sM, sS] = flashRamp(flash, ...(isBack ? FLESH_DEEP : FLESH));

  // Claws drawn cleanly under/ahead of massive knuckle fist
  drawPawClaws(ctx, pawX + 0.08, pawY + 0.04, clawRot, isBack ? 0.88 : 1.06, isBack, flash);

  // Bulging deltoid -> bent elbow -> tapered forearm/wrist -> heavy clawed knuckle fist
  const midX = (shX + elX) * 0.5;
  const midY = (shY + elY) * 0.5;
  const wMidX = (elX + pawX) * 0.5;
  const wMidY = (elY + pawY) * 0.5;
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(shX - 0.16, shY - 0.16);
      c.quadraticCurveTo(midX + 0.14, midY - 0.20, elX + 0.18, elY - 0.08);
      c.lineTo(wMidX + 0.10, wMidY - 0.04);
      c.lineTo(pawX + 0.14, pawY - 0.06);
      c.quadraticCurveTo(pawX + 0.24, pawY + 0.12, pawX + 0.05, pawY + 0.17);
      c.lineTo(pawX - 0.16, pawY + 0.15);
      c.quadraticCurveTo(wMidX - 0.12, wMidY + 0.04, elX - 0.18, elY + 0.08);
      c.quadraticCurveTo(midX - 0.22, midY + 0.06, shX - 0.20, shY + 0.12);
      c.closePath();
    },
    makeLinearGrad(ctx, shX - 0.18, shY - 0.16, pawX + 0.18, pawY + 0.16, sL, fM, fS),
    INK,
    isBack ? 0.044 : 0.05
  );

  if (!flash && !isBack) {
    // Muscular deltoid ridge, elbow crease & wrist tendons
    inkLine(ctx, [[shX - 0.08, shY - 0.10], [midX + 0.06, midY - 0.10]], 'rgba(216, 230, 250, 0.34)', 0.024);
    inkLine(ctx, [[elX - 0.06, elY + 0.03], [elX + 0.10, elY - 0.03]], INK_SOFT, 0.026);
    inkLine(ctx, [[elX + 0.02, elY + 0.04], [pawX - 0.02, pawY + 0.02]], 'rgba(12, 16, 26, 0.42)', 0.02);
    inkLine(ctx, [[pawX - 0.06, pawY + 0.07], [pawX + 0.11, pawY + 0.07]], INK_SOFT, 0.022);
  }
}

function drawTorso(ctx, flash) {
  const [fL, fM, fS] = flashRamp(flash, ...FLESH);

  // Leaner, angular predatory carrion torso (sharp hunched shoulder ridge + tucked gaunt belly)
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.88, 0.16);
      c.quadraticCurveTo(-0.98, -0.24, -0.76, -0.52);
      c.lineTo(-0.46, -0.74);
      c.quadraticCurveTo(-0.08, -0.84, 0.28, -0.62);
      c.quadraticCurveTo(0.56, -0.38, 0.56, 0.08);
      c.quadraticCurveTo(0.36, 0.34, -0.02, 0.34);
      // Gaunt tucked waist toward hind legs
      c.quadraticCurveTo(-0.44, 0.22, -0.88, 0.16);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.82, -0.80, 0.48, 0.36, fL, fM, fS),
    INK,
    0.052
  );

  if (!flash) {
    // Deep recessed ribcage underside shadow plane
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.84, 0.14);
        c.quadraticCurveTo(-0.44, 0.20, 0.0, 0.32);
        c.quadraticCurveTo(0.34, 0.30, 0.48, 0.10);
        c.quadraticCurveTo(0.14, 0.14, -0.32, 0.0);
        c.quadraticCurveTo(-0.62, -0.02, -0.84, 0.14);
        c.closePath();
      },
      'rgba(12, 18, 30, 0.38)',
      null,
      0
    );

    // Gaunt prominent rib grooves & scapular highlight
    inkLine(ctx, [[-0.50, -0.26], [-0.36, 0.12]], INK_SOFT, 0.026);
    inkLine(ctx, [[-0.32, -0.34], [-0.20, 0.14]], INK_SOFT, 0.024);
    inkLine(ctx, [[-0.14, -0.34], [-0.04, 0.12]], 'rgba(12, 16, 26, 0.42)', 0.022);
    // Faint top-left highlight along angular hunchback ridge
    inkLine(ctx, [[-0.70, -0.48], [-0.42, -0.69], [-0.06, -0.76]], 'rgba(220, 232, 250, 0.30)', 0.024);
    // Jagged healed scar across flank
    inkLine(ctx, [[-0.62, -0.34], [-0.48, -0.24], [-0.44, -0.10]], 'rgba(164, 38, 56, 0.62)', 0.024);
  }
}

function drawHeadAndMaw(ctx, hx, hy, headRot, jawOpen, windup, strike, flash) {
  ctx.save();
  ctx.translate(hx, hy);
  ctx.rotate(headRot);

  const [fL, fM, fS] = flashRamp(flash, ...FLESH);
  const [gL, gM, gS] = flashRamp(flash, ...GORE);
  const [bL, bM, bS] = flashRamp(flash, ...BONE);
  const jDrop = jawOpen * 0.34;

  // 1. Deep dark-maroon throat interior (connecting upper skull & hinged lower jaw)
  if (!flash) {
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.02, -0.06);
        c.lineTo(0.64, -0.02);
        c.lineTo(0.68, 0.14 + jDrop * 0.85);
        c.lineTo(0.08, 0.28 + jDrop * 0.65);
        c.closePath();
      },
      '#1a0912',
      INK,
      0.036
    );
    // Shadowed visceral tongue curling outward slightly in WINDUP
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.10, 0.14 + jDrop * 0.55);
        c.quadraticCurveTo(0.40, 0.02 + jDrop * 0.72, 0.66 + (windup ? 0.12 : 0), 0.16 + jDrop * 0.78);
        c.quadraticCurveTo(0.42, 0.26 + jDrop * 0.75, 0.12, 0.24 + jDrop * 0.65);
        c.closePath();
      },
      makeLinearGrad(ctx, 0.12, 0.06 + jDrop * 0.6, 0.68, 0.24 + jDrop * 0.8, gL, gM, gS),
      INK,
      0.026
    );
  }

  // 2. Enormous hinged lower jaw (swings cleanly down from back hinge at (-0.06, +0.08))
  ctx.save();
  ctx.translate(-0.04, 0.08);
  ctx.rotate(jawOpen * 0.42);
  // Lower jaw rear molars + long curved lower front canine
  shadedPoly(ctx, [[0.20, 0.06], [0.28, -0.08], [0.34, 0.06]], bL, bM, bS, INK, 0.024);
  shadedPoly(ctx, [[0.36, 0.07], [0.46, -0.10], [0.52, 0.08]], bL, bM, bS, INK, 0.026);
  shadedPoly(ctx, [[0.56, 0.06], [0.69, -0.20], [0.71, 0.08]], bL, bM, bS, INK, 0.028);
  // Jaw bone slab
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.10, 0.02);
      c.lineTo(0.76, 0.04);
      c.lineTo(0.72, 0.24);
      c.quadraticCurveTo(0.32, 0.34, -0.08, 0.22);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.04, 0.04, 0.72, 0.30, fL, fM, fS),
    INK,
    0.048
  );
  if (!flash) {
    // Crimson gumline smear along lower teeth
    inkLine(ctx, [[0.14, 0.08], [0.68, 0.08]], '#7c1a2e', 0.032);
    inkLine(ctx, [[0.08, 0.18], [0.54, 0.21]], INK_SOFT, 0.022);
  }
  ctx.restore();

  // 3. Upper asymmetric predatory fangs (behind upper lip)
  shadedPoly(ctx, [[0.18, 0.01], [0.23, 0.15], [0.29, 0.01]], bL, bM, bS, INK, 0.024);
  shadedPoly(ctx, [[0.32, 0.01], [0.40, 0.22], [0.46, 0.01]], bL, bM, bS, INK, 0.026);
  shadedPoly(ctx, [[0.51, 0.0], [0.60, 0.29], [0.67, 0.0]], bL, bM, bS, INK, 0.028);
  if (!flash) {
    // Faint crimson blood stain near tip of biggest upper canine
    poly(ctx, [[0.57, 0.16], [0.60, 0.28], [0.63, 0.16]], 'rgba(176, 26, 46, 0.58)', null, 0);
  }

  // 4. Brutish sculpted upper skull fused organically into hunched neck/shoulders (no straight robot seam!)
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.34, -0.26);
      c.quadraticCurveTo(-0.18, -0.49, 0.14, -0.49);
      c.quadraticCurveTo(0.45, -0.50, 0.68, -0.29);
      c.lineTo(0.75, -0.20);
      c.lineTo(0.66, -0.13);
      c.lineTo(0.77, -0.04);
      c.lineTo(0.73, 0.05);
      c.lineTo(0.16, 0.05);
      // Curved meaty cheek muscle bridging skull into lower jaw hinge
      c.quadraticCurveTo(0.0, 0.02, -0.10, 0.14);
      c.quadraticCurveTo(-0.28, 0.02, -0.34, -0.26);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.20, -0.48, 0.72, 0.08, fL, fM, fS),
    INK,
    0.05
  );

  // Subtle flesh tendon spanning the back of the jaw corner (breaks up mechanical clam hinge!)
  if (!flash) {
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.08, -0.02);
        c.quadraticCurveTo(0.08, 0.04, 0.10, 0.18 + jawOpen * 0.14);
        c.lineTo(-0.04, 0.18 + jawOpen * 0.12);
        c.quadraticCurveTo(-0.14, 0.08, -0.08, -0.02);
        c.closePath();
      },
      'rgba(118, 30, 44, 0.55)',
      INK,
      0.022
    );
  }

  if (!flash) {
    // Snarl nostril, heavy brow crease, skull plate highlight
    poly(ctx, [[0.58, -0.10], [0.66, -0.08], [0.63, -0.02], [0.56, -0.04]], '#181e2a', null, 0);
    inkLine(ctx, [[0.20, -0.36], [0.56, -0.26]], INK_SOFT, 0.026);
    inkLine(ctx, [[-0.08, -0.36], [0.22, -0.42]], 'rgba(218, 228, 246, 0.34)', 0.022);
    // Faint cheek sinew shadow
    inkLine(ctx, [[0.06, -0.08], [0.24, -0.02]], INK_SOFT, 0.022);

    // Fierce recessed eye socket + contained crimson ember
    eyeSocketEmber(
      ctx,
      0.42,
      -0.21,
      windup || strike ? 0.098 : 0.084,
      windup || strike ? 0.072 : 0.058,
      0.18,
      windup || strike ? '#ff334d' : '#d92943',
      '#ffd0c4'
    );
  } else {
    poly(ctx, [[0.34, -0.25], [0.50, -0.22], [0.49, -0.15], [0.34, -0.18]], '#ffffff', null, 0);
  }

  ctx.restore();
}

function drawStrikeSlash(ctx, flash) {
  const outerCol = flash ? '#ffffff' : '#e6334c';
  const innerCol = flash ? '#ffffff' : '#ffe4dc';

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.86, -0.78);
      c.quadraticCurveTo(1.56, -0.16, 1.06, 0.56);
      c.quadraticCurveTo(1.34, -0.14, 0.78, -0.66);
      c.closePath();
    },
    outerCol,
    INK,
    0.032
  );

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.92, -0.64);
      c.quadraticCurveTo(1.44, -0.16, 1.08, 0.42);
      c.quadraticCurveTo(1.28, -0.14, 0.88, -0.56);
      c.closePath();
    },
    innerCol,
    null,
    0
  );

  // Secondary bone-tinted claw streak
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.76, -0.48);
      c.quadraticCurveTo(1.30, 0.06, 0.90, 0.58);
      c.quadraticCurveTo(1.12, 0.06, 0.72, -0.40);
      c.closePath();
    },
    flash ? '#ffffff' : '#e5dfd0',
    INK,
    0.022
  );
}

function drawParts(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const windup = !dead && e.combatState === 'WINDUP';
  const strike = !dead && e.combatState === 'STRIKE';

  // Heavy prowling quadruped gait (6 combat frames / 4 distinct Bestiary HD frames)
  const phase = dead ? 0 : fc * 0.18;
  const s = Math.sin(phase);
  const c = Math.cos(phase);
  const stride = dead ? 0.06 : s * 0.22;
  const liftA = dead ? 0 : Math.max(0, c) * 0.09;
  const liftB = dead ? 0 : Math.max(0, -c) * 0.09;
  const bob = dead ? 0 : Math.abs(s) * -0.07;
  const lean = strike ? 0.18 : windup ? -0.18 : s * 0.04;

  beginSkin(ctx, e);

  // 1. Back hind leg (recessed)
  drawHindLeg(
    ctx,
    -0.58, 0.10 + bob * 0.5,
    -0.78 - stride * 0.4, 0.48 - liftB * 0.4,
    -0.66 - stride * 0.85, 0.82 - liftB,
    true,
    flash
  );

  // 2. Back knuckle-walker forearm (recessed, clearly under the chest — away from chin!)
  if (windup) {
    drawForeArm(ctx, 0.08, 0.10 + bob, 0.26, 0.50 + bob, 0.36, 0.84, 0.06, true, flash);
  } else if (strike) {
    drawForeArm(ctx, 0.16, 0.10 + bob, 0.48, 0.34 + bob, 0.72, 0.62, 0.18, true, flash);
  } else {
    drawForeArm(
      ctx,
      0.06, 0.12 + bob,
      0.24 - stride * 0.45, 0.48 - liftA * 0.3,
      0.34 - stride * 0.8, 0.84 - liftA,
      0.06 - s * 0.08,
      true,
      flash
    );
  }

  // 3. Front hind leg (lit haunch)
  drawHindLeg(
    ctx,
    -0.44, 0.14 + bob * 0.5,
    -0.58 + stride * 0.45, 0.52 - liftA * 0.4,
    -0.44 + stride * 0.9, 0.86 - liftA,
    false,
    flash
  );

  // 4. Torso + 4 curved dorsal bone spines + sculpted skull & maw
  ctx.save();
  ctx.translate(0, bob);
  ctx.rotate(lean);

  drawTorso(ctx, flash);

  // Visible dark-crimson torn-skin sockets + bone spine roots bursting directly out of flesh
  drawSpineSocket(ctx, -0.70, -0.50, 0.105, -0.45, flash);
  drawSpineSocket(ctx, -0.44, -0.68, 0.120, -0.22, flash);
  drawSpineSocket(ctx, -0.14, -0.72, 0.112, -0.04, flash);
  drawSpineSocket(ctx, 0.16, -0.62, 0.092, 0.25, flash);
  drawBoneSpine(ctx, -0.70, -0.48, -0.94, -0.96, 0.092, flash);
  drawBoneSpine(ctx, -0.44, -0.66, -0.56, -1.16, 0.108, flash);
  drawBoneSpine(ctx, -0.14, -0.70, -0.16, -1.14, 0.100, flash);
  drawBoneSpine(ctx, 0.16, -0.60, 0.24, -0.96, 0.080, flash);

  const jawOpen = windup ? 1.0 : strike ? 0.28 : 0.42 + Math.max(0, s) * 0.22;
  drawHeadAndMaw(
    ctx,
    0.34 + (strike ? 0.06 : 0),
    -0.18 + (windup ? -0.06 : strike ? 0.04 : c * 0.03),
    windup ? -0.22 : strike ? 0.14 : c * 0.04,
    jawOpen,
    windup,
    strike,
    flash
  );

  ctx.restore();

  // 5. Massive front knuckle-walker arm (anchored cleanly to shoulder at (0.04, +0.16) — well behind/below jaw!)
  if (windup) {
    // Coils high & back ready to tear downward
    drawForeArm(ctx, -0.06, 0.10 + bob, -0.02, -0.34 + bob, 0.34, -0.58 + bob, -0.55, false, flash);
  } else if (strike) {
    // Ferocious forward swipe + curved double crimson/bone claw slash
    drawForeArm(ctx, 0.04, 0.12 + bob, 0.50, -0.06 + bob, 0.96, -0.10 + bob, 0.04, false, flash);
    drawStrikeSlash(ctx, flash);
  } else {
    // Grounded heavy knuckle stride
    drawForeArm(
      ctx,
      -0.06, 0.12 + bob,
      0.06 + stride * 0.4, 0.52 - liftB * 0.3,
      0.16 + stride * 0.85, 0.88 - liftB,
      0.08 + s * 0.08,
      false,
      flash
    );
  }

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
