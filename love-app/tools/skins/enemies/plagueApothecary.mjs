/**
 * love-app/tools/skins/enemies/plagueApothecary.mjs
 * #13 — Boticário da Peste (PLAGUE_APOTHECARY) — Lote 3: Praga, Vermes & Parasitas
 * Neo-Arcane / Gothic Ink overhaul (3/4 humanoid facing +X):
 * - Striding dark leather boots beneath a layered forest-green waxed trench coat & shoulder cape
 * - Diagonal leather bandolier with aged-brass buckle & 2 miniature emerald ampoules
 * - Gothic wide-brimmed hat with brass hatband buckle & sculpted curved bone/parchment plague
 *   beak mask with dorsal seam, breathing vents & brass-rimmed glowing amber-emerald goggle lens
 * - Curved sleeved arm + dark gloved hand cradling a translucent smoked-glass alchemical flask
 *   with cork stopper, bubbling emerald miasma, glossy streak & crisp healing cross
 * - Expressive WINDUP pose (fixes legacy apothecaryTimer baker bug!): leans back preparing
 *   to hurl, raises the flask high aloft with rising emerald vapor puffs & flared goggle glow
 *
 * Envelope guardrail: baseRadius=14, MOB_CELL=160, prefScale=2.7143, maxHalf=72 px (1.894 u).
 * All pixels across all 7 frames stay inside [-1.35..+1.55] x [-1.45..+1.28] so
 * scaleFactor=2.7143 stays locked uniformly.
 */

import { getSkinCtx, getSkinFrameCount } from '../skinContext.mjs';
import {
  INK,
  INK_SOFT,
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

const COAT = ['#3c805e', '#1e4d3e', '#0d2421'];
const CAPE = ['#2b6149', '#15382e', '#091a18'];
const LEATHER = ['#4a3f3a', '#26201f', '#110e0f'];
const HAT = ['#354741', '#1a2625', '#0a1012'];
const BRASS = ['#e6bd6b', '#b08238', '#5c3f18'];
const MASK = ['#f0ede2', '#cdc7b6', '#847e70'];
const GLASS = ['#d9ece8', '#9eb8b4', '#586e6c'];
const ELIXIR = ['#68ff96', '#22cc66', '#0c6b36'];
const ELIXIR_HOT = ['#b4ffbd', '#47f27f', '#138c45'];
const CORK = ['#a6784e', '#6e4a2d', '#382214'];

function drawBoots(ctx, stride, preparing, flash) {
  const [lL, lM, lS] = flashRamp(flash, ...LEATHER);
  const backX = preparing ? -0.34 : -0.24 - stride;
  const frontX = preparing ? 0.24 : 0.14 + stride;

  // Rear boot (recessed darker)
  shadedPoly(
    ctx,
    [[backX - 0.14, 0.72], [backX + 0.12, 0.72], [backX + 0.22, 0.98], [backX - 0.16, 1.00]],
    lM, lS, '#0a080a', INK, 0.056
  );
  // Front boot
  shadedPoly(
    ctx,
    [[frontX - 0.14, 0.72], [frontX + 0.14, 0.72], [frontX + 0.28, 1.00], [frontX - 0.14, 1.02]],
    lL, lM, lS, INK, 0.058
  );
}

function drawCoatAndCape(ctx, sway, flash) {
  const [cL, cM, cS] = flashRamp(flash, ...COAT);
  const [pL, pM, pS] = flashRamp(flash, ...CAPE);
  const [lL, lM, lS] = flashRamp(flash, ...LEATHER);
  const [brL, brM, brS] = flashRamp(flash, ...BRASS);
  const [eL, eM] = flashRamp(flash, ...ELIXIR);

  // 1. Long waxed trench coat with tattered Gothic hem
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.34, -0.36);
      c.lineTo(0.32, -0.36);
      c.quadraticCurveTo(0.46, 0.16, 0.56 + sway * 0.4, 0.80);
      c.lineTo(0.28 + sway * 0.3, 0.72);
      c.lineTo(0.08 + sway * 0.3, 0.90);
      c.lineTo(-0.18 + sway * 0.4, 0.74);
      c.lineTo(-0.56 + sway * 0.5, 0.84);
      c.quadraticCurveTo(-0.44, 0.18, -0.34, -0.36);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.44, -0.34, 0.48, 0.86, cL, cM, cS),
    INK,
    0.068
  );

  if (!flash) {
    // Cool right-side vertical coat shadow fold
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.04, -0.32);
        c.lineTo(0.30, -0.32);
        c.quadraticCurveTo(0.42, 0.16, 0.52 + sway * 0.4, 0.76);
        c.lineTo(0.08 + sway * 0.3, 0.84);
        c.closePath();
      },
      'rgba(8, 22, 20, 0.36)',
      null,
      0
    );
    // Vertical cloth drape folds
    inkLine(ctx, [[-0.22, -0.02], [-0.34 + sway * 0.4, 0.68]], INK_SOFT, 0.032);
    inkLine(ctx, [[0.02, 0.04], [0.06 + sway * 0.3, 0.76]], INK_SOFT, 0.032);
    inkLine(ctx, [[-0.30, -0.18], [-0.42 + sway * 0.4, 0.56]], 'rgba(130, 214, 174, 0.28)', 0.026);
  }

  // 2. Diagonal leather bandolier across chest with brass buckle & 2 mini ampoules
  shadedPoly(
    ctx,
    [[-0.34, -0.20], [0.36, 0.20], [0.32, 0.36], [-0.38, -0.04]],
    lL, lM, lS, INK, 0.046
  );
  // Brass buckle
  shadedPoly(
    ctx,
    [[-0.08, 0.02], [0.10, 0.12], [0.04, 0.24], [-0.14, 0.14]],
    brL, brM, brS, INK, 0.034
  );
  // 2 glowing miniature healing ampoules strapped cleanly along the exposed front coat belt
  if (!flash) {
    // Dark waist belt
    shadedPoly(
      ctx,
      [[-0.41, 0.34], [0.41, 0.34], [0.43, 0.45], [-0.43, 0.45]],
      lL, lM, lS, INK, 0.04
    );
    for (const [ax, ay] of [[-0.22, 0.40], [0.06, 0.40]]) {
      ctx.save();
      ctx.translate(ax, ay);
      poly(ctx, [[-0.048, -0.09], [0.048, -0.09], [0.052, 0.095], [-0.052, 0.095]], '#d9ece8', INK, 0.03);
      poly(ctx, [[-0.034, -0.01], [0.034, -0.01], [0.038, 0.08], [-0.038, 0.08]], eL, null, 0);
      poly(ctx, [[-0.038, -0.115], [0.038, -0.115], [0.038, -0.08], [-0.038, -0.08]], CORK[1], INK, 0.022);
      ctx.restore();
    }
  }

  // 3. Classic short Gothic plague-doctor shoulder cape & high collar
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.28, -0.44);
      c.lineTo(0.28, -0.44);
      c.quadraticCurveTo(0.50, -0.26, 0.44, 0.04);
      c.lineTo(0.20, -0.04);
      c.lineTo(0.0, 0.10);
      c.lineTo(-0.24, -0.02);
      c.lineTo(-0.48, 0.08);
      c.quadraticCurveTo(-0.52, -0.24, -0.28, -0.44);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.42, -0.44, 0.44, 0.08, pL, pM, pS),
    INK,
    0.062
  );
  if (!flash) {
    inkLine(ctx, [[-0.24, -0.36], [0.16, -0.38]], 'rgba(130, 214, 174, 0.32)', 0.026);
  }
}

function drawHead(ctx, preparing, flash) {
  const [mL, mM, mS] = flashRamp(flash, ...MASK);
  const [hL, hM, hS] = flashRamp(flash, ...HAT);
  const [brL, brM, brS] = flashRamp(flash, ...BRASS);

  ctx.save();
  ctx.translate(0.02, -0.56);

  // 1. Dark hood / neck shroud behind mask
  poly(ctx, [[-0.28, -0.20], [0.24, -0.22], [0.28, 0.22], [-0.30, 0.24]], flash ? '#d8ecff' : '#12191c', INK, 0.056);

  // 2. Sculpted curved bone/parchment plague beak mask (zero hexagon + triangle!)
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.18, -0.22);
      c.quadraticCurveTo(0.08, -0.34, 0.34, -0.18);
      // Curved hooking raven beak
      c.quadraticCurveTo(0.72, -0.12, 1.00, 0.14);
      c.quadraticCurveTo(0.72, 0.22, 0.32, 0.18);
      c.quadraticCurveTo(0.02, 0.28, -0.18, 0.16);
      c.quadraticCurveTo(-0.28, -0.02, -0.18, -0.22);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.20, -0.30, 0.94, 0.22, mL, mM, mS),
    INK,
    0.064
  );

  if (!flash) {
    // Underside beak shadow plane
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.24, 0.04);
        c.quadraticCurveTo(0.60, 0.06, 0.94, 0.13);
        c.quadraticCurveTo(0.68, 0.20, 0.30, 0.16);
        c.closePath();
      },
      'rgba(96, 88, 72, 0.45)',
      null,
      0
    );
    // Dorsal leather stitching seam along beak ridge
    inkLine(ctx, [[0.30, -0.12], [0.64, -0.02], [0.92, 0.11]], INK_SOFT, 0.028);
    // Tiny breathing vent holes near beak tip
    ctx.beginPath();
    ctx.arc(0.66, 0.05, 0.026, 0, Math.PI * 2);
    ctx.arc(0.75, 0.08, 0.022, 0, Math.PI * 2);
    ctx.fillStyle = '#2b2824';
    ctx.fill();

    // 3. Brass-rimmed glowing goggle eye lens (replaces empty black dot!)
    pathFillStroke(
      ctx,
      (c) => {
        c.arc(0.18, -0.07, 0.13, 0, Math.PI * 2);
      },
      makeLinearGrad(ctx, 0.06, -0.18, 0.30, 0.04, brL, brM, brS),
      INK,
      0.042
    );
    ctx.beginPath();
    ctx.arc(0.185, -0.07, 0.082, 0, Math.PI * 2);
    ctx.fillStyle = preparing ? '#ffe87a' : '#78ff92';
    ctx.fill();
    ctx.beginPath();
    ctx.arc(0.155, -0.095, 0.032, 0, Math.PI * 2);
    ctx.fillStyle = '#ffffff';
    ctx.fill();
  }

  // 4. Wide-brimmed Gothic plague hat with beveled crown & aged-brass buckle
  // Sweeping brim
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.56, -0.20);
      c.quadraticCurveTo(0.0, -0.34, 0.54, -0.18);
      c.quadraticCurveTo(0.46, -0.10, 0.0, -0.16);
      c.quadraticCurveTo(-0.46, -0.10, -0.56, -0.20);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.54, -0.30, 0.52, -0.12, hL, hM, hS),
    INK,
    0.058
  );
  // Hat crown
  shadedPoly(
    ctx,
    [[-0.30, -0.22], [-0.34, -0.52], [0.28, -0.54], [0.30, -0.20]],
    hL, hM, hS, INK, 0.058
  );
  // Hatband & brass buckle
  shadedPoly(ctx, [[-0.31, -0.30], [0.29, -0.30], [0.30, -0.21], [-0.30, -0.21]], LEATHER[1], LEATHER[2], '#0a080a', INK, 0.032);
  shadedPoly(ctx, [[0.02, -0.32], [0.18, -0.32], [0.18, -0.19], [0.02, -0.19]], brL, brM, brS, INK, 0.03);
  if (!flash) {
    poly(ctx, [[0.06, -0.28], [0.14, -0.28], [0.14, -0.23], [0.06, -0.23]], '#1c1816', null, 0);
    inkLine(ctx, [[-0.26, -0.48], [0.18, -0.50]], 'rgba(130, 178, 162, 0.34)', 0.026);
  }

  ctx.restore();
}

function drawArmAndFlask(ctx, preparing, sway, phase, flash) {
  const [cL, cM, cS] = flashRamp(flash, ...COAT);
  const [lL, lM, lS] = flashRamp(flash, ...LEATHER);
  const [gL, gM, gS] = flashRamp(flash, ...GLASS);
  const [eL, eM, eS] = flashRamp(flash, ...(preparing ? ELIXIR_HOT : ELIXIR));
  const [ckL, ckM, ckS] = flashRamp(flash, ...CORK);

  const fx = preparing ? 0.72 : 0.68;
  const fy = preparing ? -0.36 : 0.32 + sway * 0.4;
  const fRot = preparing ? -0.26 : 0.08 + sway * 0.25;

  // 1. Curved sleeved coat arm reaching out to grip the flask (replaces straight black bar!)
  const elX = preparing ? 0.46 : 0.26;
  const elY = preparing ? -0.02 : 0.22;
  const handX = preparing ? 0.66 : 0.50;
  const handY = preparing ? -0.28 : 0.16 + sway * 0.3;

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.08, -0.18);
      c.quadraticCurveTo(elX + 0.06, elY - 0.14, handX - 0.04, handY - 0.11);
      c.lineTo(handX + 0.06, handY + 0.09);
      c.quadraticCurveTo(elX, elY + 0.14, -0.14, 0.08);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.10, -0.16, handX, handY + 0.10, cL, cM, cS),
    INK,
    0.056
  );

  // Dark leather cuff & gloved grip
  ctx.save();
  ctx.translate(handX, handY);
  ctx.rotate(preparing ? -0.6 : 0.15);
  shadedPoly(ctx, [[-0.12, -0.11], [0.10, -0.11], [0.12, 0.11], [-0.12, 0.11]], lL, lM, lS, INK, 0.044);
  ctx.restore();

  // 2. Translucent smoked-glass alchemical flask with bubbling emerald miasma!
  ctx.save();
  ctx.translate(fx, fy);
  ctx.rotate(fRot);

  // Flask rising emerald vapor puffs during WINDUP!
  if (preparing && !flash) {
    const p1 = { x: -0.02, y: -0.66, r: 0.11 };
    const p2 = { x: 0.12, y: -0.82, r: 0.085 };
    for (const pf of [p1, p2]) {
      ctx.beginPath();
      ctx.arc(pf.x, pf.y, pf.r, 0, Math.PI * 2);
      ctx.fillStyle = INK;
      ctx.fill();
      ctx.beginPath();
      ctx.arc(pf.x, pf.y, pf.r - 0.032, 0, Math.PI * 2);
      ctx.fillStyle = '#7effa4';
      ctx.fill();
    }
  }

  // Cork stopper
  shadedPoly(ctx, [[-0.10, -0.56], [0.10, -0.56], [0.08, -0.44], [-0.08, -0.44]], ckL, ckM, ckS, INK, 0.042);

  // Smoked-glass Erlenmeyer flask body (strictly clips liquid, bubbles, cross & highlight!)
  const traceFlask = (c) => {
    c.moveTo(-0.12, -0.44);
    c.lineTo(0.12, -0.44);
    c.lineTo(0.12, -0.22);
    c.quadraticCurveTo(0.38, 0.04, 0.34, 0.24);
    c.quadraticCurveTo(0.28, 0.40, 0, 0.40);
    c.quadraticCurveTo(-0.28, 0.40, -0.34, 0.24);
    c.quadraticCurveTo(-0.38, 0.04, -0.12, -0.22);
    c.closePath();
  };

  pathFillStroke(
    ctx,
    traceFlask,
    makeLinearGrad(ctx, -0.26, -0.38, 0.28, 0.36, gL, gM, gS),
    null,
    0
  );

  ctx.save();
  ctx.beginPath();
  traceFlask(ctx);
  ctx.clip();

  // Bubbling emerald healing miasma strictly sealed inside glass walls
  const slosh = preparing ? 0.035 : Math.sin(phase * 1.6) * 0.035;
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.42, 0.0 + slosh);
      c.quadraticCurveTo(0, -0.05 - slosh, 0.42, 0.0 - slosh);
      c.lineTo(0.42, 0.48);
      c.lineTo(-0.42, 0.48);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.24, -0.02, 0.26, 0.34, eL, eM, eS),
    null,
    0
  );

  if (!flash) {
    // Crisp dark meniscus rim separating liquid surface & glass
    inkLine(ctx, [[-0.40, 0.0 + slosh], [0, -0.05 - slosh], [0.40, 0.0 - slosh]], 'rgba(11, 54, 34, 0.55)', 0.026);

    // 2 crisp bubbling dots inside liquid
    ctx.beginPath();
    ctx.arc(-0.14, 0.10, 0.038, 0, Math.PI * 2);
    ctx.arc(0.16, 0.23, 0.030, 0, Math.PI * 2);
    ctx.fillStyle = '#e8ffed';
    ctx.fill();

    // Crisp alchemical healing cross (preserves instant healer role readability!)
    poly(ctx, [[-0.10, 0.11], [0.10, 0.11], [0.10, 0.19], [-0.10, 0.19]], '#0b3622', null, 0);
    poly(ctx, [[-0.04, 0.05], [0.04, 0.05], [0.04, 0.25], [-0.04, 0.25]], '#0b3622', null, 0);

    // Glossy diagonal glass reflection streak inside wall
    inkLine(ctx, [[-0.20, -0.04], [-0.08, -0.26]], 'rgba(255, 255, 255, 0.72)', 0.034);
  }
  ctx.restore();

  // Re-stroke crisp outer glass contour & neck collar OVER clipped interior
  ctx.beginPath();
  traceFlask(ctx);
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.062;
  ctx.stroke();

  if (!flash) {
    inkLine(ctx, [[0.14, -0.44], [-0.14, -0.44]], '#263834', 0.064);
  }

  ctx.restore();
}

function drawParts(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const preparing = !dead && (e.combatState === 'WINDUP' || (e.apothecaryTimer || 0) > 88);
  const phase = dead ? 0 : fc * 0.15;
  const stride = dead || preparing ? 0 : Math.sin(phase) * 0.16;
  const bob = dead || preparing ? 0 : -Math.abs(Math.cos(phase)) * 0.045;
  const sway = dead ? 0 : Math.sin(phase) * 0.05;

  beginSkin(ctx, e);
  ctx.translate(0, bob);
  if (preparing) {
    ctx.rotate(-0.10);
  }

  drawBoots(ctx, stride, preparing, flash);
  drawCoatAndCape(ctx, sway, flash);
  drawHead(ctx, preparing, flash);
  drawArmAndFlask(ctx, preparing, sway, phase, flash);

  endSkin(ctx);
}

export const animationFrequency = 0.15;
export function draw(e) {
  drawParts(e);
}
export function drawBody(e) {
  drawParts(e);
}
export function drawLive() {}
