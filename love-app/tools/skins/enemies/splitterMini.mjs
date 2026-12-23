/**
 * love-app/tools/skins/enemies/splitterMini.mjs
 * #11 — Parasita Célula (SPLITTER_MINI) — Lote 3: Praga, Vermes & Parasitas
 * Neo-Arcane / Gothic Ink overhaul (top-down leaping cellular larva facing +X, centered (0,0)):
 * - Direct visual offspring of the coiled embryonic larvae inside #10 SPLITTER!
 * - 3 rounded translucent gelatinous-teal rings with damp glossy highlights, short lateral
 *   propulsion nubs & glowing mint cellular nucleus visible inside the central ring
 * - Whipping viscous flagellum tail tipped with a cyan mucus droplet (replaces blunt cut hexagon)
 * - Rounded voracious head with 2 bright amber eyes, dark abyssal gullet, curved ivory fangs
 *   tipped with cyan mucus & projecting gelatinous stinger/tongue on WINDUP
 * - Expressive WINDUP spring coil (compressed body, bright swollen nucleus, wide open jaws)
 *
 * Envelope guardrail: baseRadius=9, MOB_CELL=160, prefScale=2.8, 1.0 u = 25.2 px.
 * All pixels stay inside [-1.65..+1.35] x [-0.86..+0.86] so scaleFactor=2.8 stays locked.
 */

import { getSkinCtx, getSkinFrameCount } from '../skinContext.mjs';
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

const BODY = ['#38ebd4', '#108890', '#062f3b'];
const BODY_TAIL = ['#1ea39e', '#0a525e', '#041f29'];
const CORE = ['#ccfff4', '#63f5dc', '#188f88'];
const CORE_HOT = ['#ffffff', '#9effeb', '#22b8a8'];
const BONE = [BONE_LIGHT, BONE_MID, BONE_DARK];

function drawFlagellum(ctx, tailX, tailY, phase, windup, flash) {
  const [tL, tM, tS] = flashRamp(flash, ...BODY_TAIL);
  const [cL, cM, cS] = flashRamp(flash, ...(windup ? CORE_HOT : CORE));
  const flick = windup ? 0.08 : Math.sin(phase - 2.6) * 0.24;

  // Whipping viscous tail strand
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(tailX + 0.06, tailY - 0.14);
      c.quadraticCurveTo(tailX - 0.26, tailY + flick * 0.6 - 0.09, tailX - 0.56, tailY + flick);
      c.quadraticCurveTo(tailX - 0.26, tailY + flick * 0.6 + 0.09, tailX + 0.06, tailY + 0.14);
      c.closePath();
    },
    makeLinearGrad(ctx, tailX + 0.06, tailY, tailX - 0.56, tailY + flick, tL, tM, tS),
    INK,
    0.08
  );

  // Small glowing cyan mucus droplet at whip tip
  const dx = tailX - 0.58;
  const dy = tailY + flick;
  pathFillStroke(
    ctx,
    (c) => {
      c.arc(dx, dy, windup ? 0.115 : 0.095, 0, Math.PI * 2);
    },
    makeLinearGrad(ctx, dx - 0.08, dy - 0.08, dx + 0.08, dy + 0.08, cL, cM, cS),
    INK,
    0.062
  );
  if (!flash) {
    ctx.beginPath();
    ctx.arc(dx - 0.025, dy - 0.03, 0.03, 0, Math.PI * 2);
    ctx.fillStyle = '#ffffff';
    ctx.fill();
  }
}

function drawRing(ctx, x, y, rx, ry, ringIdx, windup, flash) {
  const isTail = ringIdx === 2;
  const isMid = ringIdx === 1;
  const [bL, bM, bS] = flashRamp(flash, ...(isTail ? BODY_TAIL : BODY));
  const [cL, cM, cS] = flashRamp(flash, ...(windup ? CORE_HOT : CORE));

  // Short lateral propulsion nubs / cilia spurs
  if (ringIdx <= 1) {
    for (const side of [-1, 1]) {
      shadedPoly(
        ctx,
        [
          [x + 0.06, y + side * (ry - 0.08)],
          [x - 0.18, y + side * (ry + (windup ? 0.18 : 0.15))],
          [x - 0.14, y + side * (ry - 0.10)],
        ],
        bM, bS, '#041a22', INK, 0.062
      );
    }
  }

  // Rounded wet gelatinous larva ring
  pathFillStroke(
    ctx,
    (c) => {
      c.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2);
    },
    makeLinearGrad(ctx, x - rx * 0.4, y - ry, x + rx * 0.5, y + ry, bL, bM, bS),
    INK,
    0.088
  );

  if (!flash) {
    // Cool lower/back translucent shadow crescent
    pathFillStroke(
      ctx,
      (c) => {
        c.ellipse(x + 0.02, y + ry * 0.34, rx * 0.72, ry * 0.42, 0, 0, Math.PI * 2);
      },
      'rgba(4, 24, 34, 0.34)',
      null,
      0
    );

    // Bioluminescent cellular nucleus visible through the central segment!
    if (isMid) {
      const nScale = windup ? 1.2 : 1.0;
      pathFillStroke(
        ctx,
        (c) => {
          c.ellipse(x, y - 0.02, 0.21 * nScale, 0.145 * nScale, 0, 0, Math.PI * 2);
        },
        makeLinearGrad(ctx, x - 0.16, y - 0.12, x + 0.16, y + 0.12, cL, cM, cS),
        '#0c595c',
        0.036
      );
      ctx.beginPath();
      ctx.ellipse(x - 0.06, y - 0.06, 0.07 * nScale, 0.04 * nScale, -0.25, 0, Math.PI * 2);
      ctx.fillStyle = '#ffffff';
      ctx.fill();
    } else {
      // Wet glassy dorsal specular streak
      inkLine(ctx, [[x - rx * 0.42, y - ry * 0.54], [x + rx * 0.26, y - ry * 0.56]], 'rgba(214, 255, 246, 0.56)', 0.048);
    }
  }
}

function drawHead(ctx, hx, hy, windup, phase, flash) {
  const [bL, bM, bS] = flashRamp(flash, ...BODY);
  const [bEL, bEM, bES] = flashRamp(flash, ...BONE);
  const [cL] = flashRamp(flash, ...(windup ? CORE_HOT : CORE));
  const gape = windup ? 0.16 : Math.abs(Math.sin(phase)) * 0.04;

  ctx.save();
  ctx.translate(hx, hy);

  // 1. Deep dark gullet behind fangs
  pathFillStroke(
    ctx,
    (c) => {
      c.ellipse(0.32, 0, 0.24 + gape * 0.3, 0.24 + gape * 0.85, 0, 0, Math.PI * 2);
    },
    flash ? '#d8ecff' : '#09141d',
    INK,
    0.068
  );

  // 2. Projecting gelatinous stinger/tongue on WINDUP (leap anticipation!)
  if (windup) {
    shadedPoly(
      ctx,
      [[0.22, -0.09], [0.78, 0], [0.22, 0.09]],
      cL, '#36f0d2', '#108582', INK, 0.056
    );
  }

  // 3. Curved ivory fangs with cyan mucus tips
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(1, side);
    ctx.translate(0.28, 0.18 + gape * 0.72);
    ctx.rotate(windup ? -0.18 : 0.06);
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.08, -0.09);
        c.quadraticCurveTo(0.22, -0.02, 0.42, -0.18);
        c.quadraticCurveTo(0.24, 0.14, -0.06, 0.10);
        c.closePath();
      },
      makeLinearGrad(ctx, -0.06, 0.08, 0.40, -0.16, bES, bEM, bEL),
      INK,
      0.062
    );
    if (!flash) {
      poly(ctx, [[0.24, -0.06], [0.40, -0.18], [0.30, 0.0]], '#8fffe8', null, 0);
    }
    ctx.restore();
  }

  // 4. Rounded voracious larval head
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.22, -0.34);
      c.quadraticCurveTo(0.10, -0.50, 0.40, -0.28);
      c.quadraticCurveTo(0.36, 0, 0.40, 0.28);
      c.quadraticCurveTo(0.10, 0.50, -0.22, 0.34);
      c.quadraticCurveTo(-0.16, 0, -0.22, -0.34);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.20, -0.44, 0.38, 0.42, bL, bM, bS),
    INK,
    0.09
  );

  if (!flash) {
    // Damp specular brow glint
    inkLine(ctx, [[-0.08, -0.30], [0.18, -0.34]], 'rgba(220, 255, 248, 0.60)', 0.042);

    // 2 bright amber eyes matching the coiled larvae inside #10 SPLITTER!
    for (const side of [-1, 1]) {
      ctx.beginPath();
      ctx.ellipse(0.16, side * 0.20, 0.11, 0.088, side * -0.2, 0, Math.PI * 2);
      ctx.fillStyle = '#09161c';
      ctx.fill();
      ctx.beginPath();
      ctx.ellipse(0.18, side * 0.20, 0.068, 0.056, side * -0.2, 0, Math.PI * 2);
      ctx.fillStyle = windup ? '#ffe975' : '#ffbf3b';
      ctx.fill();
      ctx.beginPath();
      ctx.arc(0.20, side * 0.182, 0.025, 0, Math.PI * 2);
      ctx.fillStyle = '#fff9d6';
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

  beginSkin(ctx, e);

  // Spring coil compression on WINDUP
  if (windup) {
    ctx.scale(0.84, 1.15);
  }
  ctx.translate(0.06, 0);

  const ringXs = [0.0, -0.44, -0.84];
  const ringRxs = [0.34, 0.31, 0.25];
  const ringRys = [0.43, 0.38, 0.30];
  const ringYs = ringXs.map((_, i) => (dead ? 0 : Math.sin(phase - i * 0.95) * (windup ? 0.04 : 0.12)));

  // 1. Whipping viscous flagellum tail & cyan droplet
  drawFlagellum(ctx, ringXs[2] - 0.14, ringYs[2], phase, windup, flash);

  // 2. 3 rounded gelatinous rings (posterior -> anterior)
  for (let i = 2; i >= 0; i--) {
    drawRing(ctx, ringXs[i], ringYs[i], ringRxs[i], ringRys[i], i, windup, flash);
  }

  // 3. Voracious head with amber eyes, curved fangs & WINDUP stinger
  drawHead(ctx, 0.34, ringYs[0] * 0.5, windup, phase, flash);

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
