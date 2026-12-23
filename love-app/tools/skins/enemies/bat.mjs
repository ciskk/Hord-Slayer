/**
 * love-app/tools/skins/enemies/bat.mjs
 * #5 — Morcego Carmesim (BAT) — Lote 2: Enxame Vampírico & Alados
 * Neo-Arcane / Gothic Ink overhaul:
 * - Articulated curved leather bat wings with concave scalloped edges, bone phalanges,
 *   and sharp ivory thumb claws (zero rigid origami triangles!)
 * - Translucent crimson -> deep wine wing membrane gradient
 * - Furry dark-plum vampiric torso with chest ruff tufts & tucked clawed hind feet
 * - Tall notched Gothic ears with shaded crimson hollows, upturned snout,
 *   slanted recessed amber-gold slit eyes & open shrieking mouth with curved ivory fangs
 * - Expressive 2-stage articulated wingbeat (6 combat / 4 Bestiary HD frames),
 *   sleek dive-tuck WINDUP, and flared STRIKE with curved double amber-crimson arc
 *
 * Envelope & ink guardrail (baseRadius=4.5):
 * Wing span stays inside ~[-2.40..+2.40] x [-1.55..+1.15] so scaleFactor=2.8 stays locked.
 */

import { getSkinCtx, getSkinFrameCount, getRelativeAimAngle } from '../skinContext.mjs';
import {
  INK,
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

const WING_MEMBRANE = ['#f03254', '#b81738', '#4a091c'];
const WING_MEMBRANE_SHADE = ['#8e112c', '#540a1e', '#26040e'];
const WING_BONE = ['#57273a', '#301322', '#170811'];
const FUR = ['#632036', '#381020', '#19060f'];
const EAR_INNER = ['#9e1f3c', '#5e0f24', '#2c0612'];
const BONE = [BONE_LIGHT, BONE_MID, BONE_DARK];

function drawWing(ctx, side, elbowY, tipY, foldX, notched, windup, flash) {
  ctx.save();
  ctx.scale(side, 1);

  const [mL, mM, mS] = flashRamp(flash, ...WING_MEMBRANE);
  const [msL, msM, msS] = flashRamp(flash, ...WING_MEMBRANE_SHADE);
  const [bL, bM, bS] = flashRamp(flash, ...WING_BONE);
  const [cL, cM, cS] = flashRamp(flash, ...BONE);

  // Articulated 2-joint wing skeleton coordinates
  const shX = 0.24, shY = -0.18;
  const elX = (windup ? 0.68 : 0.96) * foldX;
  const elY = (windup ? -0.82 : -0.78) + elbowY;
  const tpX = (windup ? 1.48 : 2.26) * foldX;
  const tpY = (windup ? -0.96 : -0.72) + tipY;

  // Scalloped lower membrane finger tips
  const f1X = (windup ? 1.18 : 1.72) * foldX;
  const f1Y = (windup ? 0.14 : 0.10) + tipY * 0.55;
  const f2X = (windup ? 0.80 : 1.06) * foldX;
  const f2Y = (windup ? 0.56 : 0.58) + elbowY * 0.35;
  const hipX = 0.22, hipY = 0.44;

  // 1. Curved scalloped leather membrane
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(shX, shY);
      c.quadraticCurveTo((shX + elX) * 0.5, (shY + elY) * 0.5 - 0.10, elX, elY);
      c.quadraticCurveTo((elX + tpX) * 0.5, (elY + tpY) * 0.5 - 0.12, tpX, tpY);
      // Outer concave scallop (with small organic vampire notch on one wing)
      if (notched) {
        const mx = (tpX + f1X) * 0.5 - 0.12;
        const my = (tpY + f1Y) * 0.5 - 0.02;
        c.quadraticCurveTo(tpX * 0.82 + f1X * 0.18 - 0.12, tpY * 0.6 + f1Y * 0.4, mx, my);
        c.lineTo(mx - 0.16, my - 0.08);
        c.lineTo(mx - 0.05, my + 0.12);
        c.quadraticCurveTo(f1X + 0.02, f1Y - 0.08, f1X, f1Y);
      } else {
        c.quadraticCurveTo(elX + (tpX - elX) * 0.45, (tpY + f1Y) * 0.5, f1X, f1Y);
      }
      // Mid concave scallop
      c.quadraticCurveTo((f1X + f2X) * 0.5 - 0.10, (f1Y + f2Y) * 0.5 - 0.26, f2X, f2Y);
      // Inner flank scallop
      c.quadraticCurveTo((f2X + hipX) * 0.5 - 0.04, (f2Y + hipY) * 0.5 - 0.30, hipX, hipY);
      c.closePath();
    },
    makeLinearGrad(ctx, shX, Math.min(elY, tpY), tpX * 0.9, f2Y, mL, mM, mS),
    INK,
    0.088
  );

  // 2. Darker interior membrane panel for crisp layered Gothic depth
  if (!flash) {
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(shX + 0.02, shY + 0.06);
        c.lineTo(elX - 0.02, elY + 0.10);
        c.lineTo(f2X, f2Y - 0.06);
        c.quadraticCurveTo((f2X + hipX) * 0.5 - 0.04, (f2Y + hipY) * 0.5 - 0.28, hipX, hipY - 0.02);
        c.closePath();
      },
      makeLinearGrad(ctx, shX, shY, f2X, f2Y, msL, msM, msS),
      null,
      0
    );

    // Subtle crimson highlight near upper leading edge
    inkLine(
      ctx,
      [[elX + 0.08, elY + 0.06], [(elX + tpX) * 0.55, (elY + tpY) * 0.5 + 0.02]],
      'rgba(255, 166, 178, 0.38)',
      0.055
    );
  }

  // 3. Curved wing finger phalanges (internal bone ribs)
  const drawRib = (x1, y1, x2, y2, w) => {
    ctx.beginPath();
    ctx.moveTo(x1, y1);
    ctx.quadraticCurveTo((x1 + x2) * 0.5 + 0.06, (y1 + y2) * 0.5 - 0.08, x2, y2);
    ctx.strokeStyle = flash ? '#ffffff' : INK;
    ctx.lineWidth = w + 0.05;
    ctx.stroke();
    ctx.strokeStyle = flash ? '#eef6ff' : bM;
    ctx.lineWidth = w;
    ctx.stroke();
  };
  drawRib(elX, elY + 0.02, f1X, f1Y, 0.052);
  drawRib(elX - 0.02, elY + 0.02, f2X, f2Y, 0.048);

  // 4. Strong leading bone arm (shoulder -> elbow -> wingtip)
  ctx.beginPath();
  ctx.moveTo(shX, shY);
  ctx.quadraticCurveTo((shX + elX) * 0.5, (shY + elY) * 0.5 - 0.08, elX, elY);
  ctx.quadraticCurveTo((elX + tpX) * 0.5, (elY + tpY) * 0.5 - 0.10, tpX, tpY);
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.165;
  ctx.stroke();
  ctx.strokeStyle = flash ? '#ffffff' : bL;
  ctx.lineWidth = 0.085;
  ctx.stroke();

  // 5. Sharp ivory thumb claw perched on the wing elbow!
  shadedPoly(
    ctx,
    [[elX - 0.08, elY - 0.02], [elX + 0.10, elY - 0.34], [elX + 0.12, elY + 0.02]],
    cL, cM, cS, INK, 0.05
  );

  ctx.restore();
}

function drawTorso(ctx, flash) {
  const [fL, fM, fS] = flashRamp(flash, ...FUR);
  const [cL, cM, cS] = flashRamp(flash, ...BONE);

  // Tiny tucked clawed hind feet beneath tail membrane
  for (const side of [-1, 1]) {
    poly(
      ctx,
      [[side * 0.12, 0.56], [side * 0.28, 0.80], [side * 0.10, 0.72]],
      flash ? '#ffffff' : cM,
      INK,
      0.048
    );
  }

  // Pointed gothic furry torso / tail membrane
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.34, -0.34);
      c.lineTo(0.34, -0.34);
      c.quadraticCurveTo(0.46, 0.04, 0.34, 0.34);
      c.lineTo(0.20, 0.58);
      c.lineTo(0, 0.84);
      c.lineTo(-0.20, 0.58);
      c.lineTo(-0.34, 0.34);
      c.quadraticCurveTo(-0.46, 0.04, -0.34, -0.34);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.34, -0.34, 0.34, 0.82, fL, fM, fS),
    INK,
    0.092
  );

  if (!flash) {
    // Subtle chest fur-ruff chevrons & top highlight
    inkLine(ctx, [[-0.22, -0.02], [0, 0.12], [0.22, -0.02]], 'rgba(182, 82, 108, 0.40)', 0.052);
    inkLine(ctx, [[-0.14, 0.22], [0, 0.34], [0.14, 0.22]], 'rgba(18, 6, 12, 0.55)', 0.048);
  }
}

function drawHead(ctx, windup, strike, flash) {
  const [fL, fM, fS] = flashRamp(flash, ...FUR);
  const [eL, eM, eS] = flashRamp(flash, ...EAR_INNER);
  const [bL, bM, bS] = flashRamp(flash, ...BONE);

  // 1. Tall Gothic pointed ears (with outer notch & shaded crimson inner hollow)
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    if (windup) ctx.rotate(0.18); // Ears pin slightly back in dive!
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.10, -0.60);
        c.quadraticCurveTo(0.24, -1.04, 0.54, -1.36);
        // Subtle gothic outer ear notch
        c.lineTo(0.58, -0.96);
        c.lineTo(0.49, -0.90);
        c.lineTo(0.62, -0.74);
        c.lineTo(0.50, -0.44);
        c.closePath();
      },
      makeLinearGrad(ctx, 0.14, -1.34, 0.56, -0.46, fL, fM, fS),
      INK,
      0.088
    );
    if (!flash) {
      pathFillStroke(
        ctx,
        (c) => {
          c.moveTo(0.24, -0.64);
          c.quadraticCurveTo(0.32, -0.96, 0.49, -1.16);
          c.lineTo(0.47, -0.60);
          c.closePath();
        },
        makeLinearGrad(ctx, 0.26, -1.12, 0.48, -0.62, eL, eM, eS),
        null,
        0
      );
    }
    ctx.restore();
  }

  // 2. Sculpted vampire bat head with cheek fur tufts
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0, -0.74);
      c.quadraticCurveTo(0.30, -0.82, 0.48, -0.58);
      c.lineTo(0.62, -0.42);
      c.lineTo(0.48, -0.30);
      c.lineTo(0.52, -0.14);
      c.quadraticCurveTo(0.26, 0.08, 0, 0.10);
      c.quadraticCurveTo(-0.26, 0.08, -0.52, -0.14);
      c.lineTo(-0.48, -0.30);
      c.lineTo(-0.62, -0.42);
      c.lineTo(-0.48, -0.58);
      c.quadraticCurveTo(-0.30, -0.82, 0, -0.74);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.48, -0.78, 0.48, 0.08, fL, fM, fS),
    INK,
    0.09
  );

  // 3. Shrieking open mouth cavity + curved ivory vampire fangs
  const mouthDrop = windup || strike ? 0.10 : 0;
  if (!flash) {
    poly(
      ctx,
      [[-0.30, -0.22], [0.30, -0.22], [0.22, -0.02 + mouthDrop], [0, 0.03 + mouthDrop], [-0.22, -0.02 + mouthDrop]],
      '#14050b',
      INK,
      0.04
    );
  }
  // Curved sharp ivory fangs
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.10, -0.21);
        c.lineTo(0.27, -0.21);
        c.quadraticCurveTo(0.21, 0.06 + mouthDrop * 0.6, 0.14, 0.24 + mouthDrop * 0.6);
        c.quadraticCurveTo(0.12, 0.04, 0.10, -0.21);
        c.closePath();
      },
      makeLinearGrad(ctx, 0.10, -0.21, 0.25, 0.24, bL, bM, bS),
      INK,
      0.046
    );
    ctx.restore();
  }

  // 4. Snarling upturned vampire nose-leaf
  if (!flash) {
    poly(ctx, [[-0.09, -0.30], [0, -0.44], [0.09, -0.30], [0, -0.25]], '#9e2644', INK, 0.036);
  }

  // 5. Slanted recessed amber-gold predatory slit eyes (contained, zero blurry halo!)
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    if (!flash) {
      poly(ctx, [[0.09, -0.42], [0.36, -0.58], [0.34, -0.36], [0.10, -0.32]], '#12060c', null, 0);
      poly(
        ctx,
        [[0.12, -0.40], [0.32, -0.52], [0.30, -0.39], [0.13, -0.36]],
        windup || strike ? '#ffd452' : '#ffaa28',
        null,
        0
      );
      poly(ctx, [[0.19, -0.44], [0.28, -0.48], [0.25, -0.41]], '#fff8d4', null, 0);
    } else {
      poly(ctx, [[0.11, -0.42], [0.33, -0.53], [0.31, -0.38], [0.12, -0.35]], '#ffffff', null, 0);
    }
    ctx.restore();
  }
}

function drawStrikeArc(ctx, flash) {
  const outerCol = flash ? '#ffffff' : '#f23254';
  const innerCol = flash ? '#ffffff' : '#ffe399';

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.86, -0.78);
      c.quadraticCurveTo(1.74, -0.02, 0.90, 0.72);
      c.quadraticCurveTo(1.36, -0.02, 0.78, -0.62);
      c.closePath();
    },
    outerCol,
    INK,
    0.055
  );

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.96, -0.60);
      c.quadraticCurveTo(1.52, -0.02, 0.98, 0.52);
      c.quadraticCurveTo(1.28, -0.02, 0.92, -0.50);
      c.closePath();
    },
    innerCol,
    null,
    0
  );
}

function drawParts(e, body, slash) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const windup = !dead && e.combatState === 'WINDUP';
  const strike = !dead && e.combatState === 'STRIKE';

  // Articulated 2-stage wingbeat with phase lag between elbow and wingtip!
  const freq = strike ? 0.68 : 0.42;
  const phase = dead ? 0 : fc * freq;
  const s = Math.sin(phase);
  const tipLag = Math.sin(phase - 0.58);

  const elbowY = dead ? 0.45 * e.deathPose : windup ? -0.18 : strike ? -0.26 : s * 0.48;
  const tipY = dead ? 0.75 * e.deathPose : windup ? 0.14 : strike ? -0.18 : tipLag * 0.66;
  const foldX = windup ? 0.76 : strike ? 1.02 : 1.0 - Math.max(0, -s) * 0.08;
  const bob = dead ? 0 : windup ? -0.06 : strike ? 0.04 : -s * 0.12;

  beginSkin(ctx, e);
  ctx.translate(0, bob);
  if (windup) ctx.rotate(0.20);
  if (strike) ctx.rotate(0.10);

  if (body) {
    drawWing(ctx, -1, elbowY, tipY, foldX, false, windup, flash);
    drawWing(ctx, 1, elbowY, tipY, foldX, true, windup, flash);
    drawTorso(ctx, flash);
    drawHead(ctx, windup, strike, flash);
  }

  if (strike && slash) {
    ctx.save();
    ctx.rotate(getRelativeAimAngle(e.attackAngle ?? (e.facing === -1 ? Math.PI : 0), e.facing || 1));
    drawStrikeArc(ctx, flash);
    ctx.restore();
  }

  endSkin(ctx);
}

export const animationFrequency = 0.42;
export function draw(e) {
  drawParts(e, true, true);
}
export function drawBody(e) {
  drawParts(e, true, false);
}
export function drawLive(e) {
  if (e.combatState === 'STRIKE') drawParts(e, false, true);
}
