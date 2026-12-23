/**
 * love-app/tools/skins/minibosses/siegeCaptain.mjs
 * #20 — Capitão de Cerco (SIEGE_CAPTAIN) — MINIBOSS (Lote 4 Finale: Legião Blindada, Cárcere & Cerco)
 * Neo-Arcane / Gothic Ink overhaul (armored siege mortar carriage facing +X):
 * - Articulated iron siege treads with 4 rotating spoked/cogged steel wheels (genuinely animates
 *   CHASE:0 vs CHASE:1 and upgrades Bestiary HD from static 1 frame -> animated 4 frames!)
 * - Beveled crimson-steel armored hull (100% clipped ctx.clip() + INK re-stroke!), aged-bronze trim,
 *   rivets, iron bow ram spur & glowing ember cracks when ENRAGED
 * - Veteran strategist captain rising from the armored hatch with riveted crimson pauldrons,
 *   angular glowing visor & layered swaying plumed crest + rear tactical war pennant & exhaust stack
 * - Forged siege mortar-cannon with bronze elevating gear, twin reinforcing bronze hoops,
 *   soot-darkened flanged muzzle & crisp geometric muzzle blast (zero blurry AI halos!)
 * - All 7 combat poses truly distinct (driven by frameCount + actionState + enraged!):
 *   - CHASE:0..1: rolling treads/cogwheels, swaying plume & pennant, glowing internal coal
 *   - WINDUP: barrel elevated high (-0.42 rad) for barrage with blazing gold muzzle & rear sparks
 *   - STRIKE: heavy barrel recoil, hull kick tilt & sharp geometric gold/ember muzzle blast
 *   - RECOVERY: barrel drooped (+0.14 rad), dark visor & inked cooling smoke puffs from muzzle/stack
 *   - ENRAGED / ENRAGED_STRIKE: crimson-ember hull fissures, blazing ruby plume & furious blast
 *
 * Envelope guardrail: baseRadius=26, MB_CELL=256, prefScale=2.2308, maxHalf=120 px (2.0689 R).
 * All pixels across all 7 poses stay strictly inside X ∈ [-1.52, +1.92], Y ∈ [-1.52, +1.20]
 * so scaleFactor=2.2308 locks uniformly.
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
  metalRivet,
  flashRamp,
} from '../skinStyle.mjs';

const IRON_DARK = ['#525a6b', '#2b303d', '#11141c'];
const IRON_MID = ['#7c8699', '#454e5e', '#1f2530'];
const CRIMSON_PLATE = ['#c42348', '#7c122e', '#360717'];
const BRONZE = ['#d9b066', '#946b2f', '#473012'];
const EMBER_GOLD = ['#fff3b8', '#f5b832', '#b85c10'];
const EMBER_RAGE = ['#ffd6de', '#ff3652', '#8f0a20'];
const SMOKE = ['#727a8c', '#454b59', '#222630'];

function traceHull(c) {
  c.moveTo(-0.88, -0.36);
  c.lineTo(0.40, -0.40);
  c.lineTo(0.76, -0.02);
  c.lineTo(0.84, 0.42);
  c.lineTo(-0.94, 0.42);
  c.closePath();
}

function drawRearPennantAndStack(ctx, sway, enraged, wind, recovery, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [cpL, cpM, cpS] = flashRamp(flash, ...CRIMSON_PLATE);
  const [brL, brM] = flashRamp(flash, ...BRONZE);
  const [acL, acM] = flashRamp(flash, ...(enraged ? EMBER_RAGE : EMBER_GOLD));
  const [smL, smM, smS] = flashRamp(flash, ...SMOKE);

  // Rear riveted iron exhaust smokestack
  shadedPoly(ctx, [[-0.86, -0.76], [-0.66, -0.76], [-0.62, -0.26], [-0.90, -0.26]], irL, irM, irS, INK, 0.044);
  shadedPoly(ctx, [[-0.90, -0.82], [-0.62, -0.82], [-0.62, -0.72], [-0.90, -0.72]], brL, brM, '#402a10', INK, 0.038);

  if (!flash) {
    if (recovery) {
      // Crisp inked cooling smoke puffs drifting from stack
      const p1 = { x: -0.82 + sway * 0.6, y: -0.98, r: 0.12 };
      const p2 = { x: -0.96 + sway * 1.1, y: -1.16, r: 0.15 };
      for (const pf of [p1, p2]) {
        ctx.beginPath();
        ctx.arc(pf.x, pf.y, pf.r, 0, Math.PI * 2);
        ctx.fillStyle = makeLinearGrad(ctx, pf.x - pf.r, pf.y - pf.r, pf.x + pf.r, pf.y + pf.r, smL, smM, smS);
        ctx.fill();
        ctx.strokeStyle = INK;
        ctx.lineWidth = 0.034;
        ctx.stroke();
      }
    } else if (enraged || wind) {
      // Contained crisp spark jets
      poly(ctx, [[-0.82, -0.82], [-0.76, -1.06], [-0.70, -0.82]], acM, null, 0);
      poly(ctx, [[-0.79, -0.82], [-0.76, -0.96], [-0.73, -0.82]], acL, null, 0);
    }
  }

  // Tactical rear iron war banner pole & tattered pennant
  const px = -1.02;
  inkLine(ctx, [[px + 0.08, -0.24], [px + 0.04, -1.16]], INK, 0.068);
  inkLine(ctx, [[px + 0.08, -0.24], [px + 0.04, -1.16]], '#5d687d', 0.03);
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(px + 0.04, -1.12);
      c.lineTo(px - 0.36, -1.00 + sway * 0.6);
      c.lineTo(px - 0.24, -0.88 + sway * 0.4);
      c.lineTo(px - 0.40, -0.74 + sway * 0.7);
      c.lineTo(px + 0.06, -0.80);
      c.closePath();
    },
    makeLinearGrad(ctx, px - 0.38, -1.10, px + 0.06, -0.76, cpL, cpM, cpS),
    INK,
    0.038
  );
  if (!flash) {
    poly(ctx, [[px + 0.04, -1.20], [px + 0.09, -1.12], [px + 0.04, -1.08], [px - 0.01, -1.12]], acL, INK, 0.024);
  }
}

function drawCaptain(ctx, plumeSway, enraged, recovery, flash) {
  const [cpL, cpM, cpS] = flashRamp(flash, ...CRIMSON_PLATE);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [acL, acM, acS] = flashRamp(flash, ...(enraged ? EMBER_RAGE : EMBER_GOLD));

  // Riveted commander pauldrons rising from turret hatch
  shadedPoly(ctx, [[-0.58, -0.38], [-0.26, -0.58], [0.22, -0.54], [0.34, -0.32]], cpL, cpM, cpS, INK, 0.048);
  if (!flash) {
    metalRivet(ctx, -0.44, -0.42, 0.026, brL);
    metalRivet(ctx, 0.22, -0.42, 0.026, brL);
  }

  // Layered strategist plumed crest (sways noticeably with frameCount!)
  const tracePlume = (c) => {
    c.moveTo(-0.34, -1.00);
    c.quadraticCurveTo(-0.48 + plumeSway * 0.9, -1.44, -0.02 + plumeSway * 0.4, -1.44);
    c.quadraticCurveTo(0.28 + plumeSway * 0.2, -1.36, 0.26, -0.96);
    c.lineTo(0.10, -0.90);
    c.lineTo(-0.22, -0.92);
    c.closePath();
  };
  pathFillStroke(
    ctx,
    tracePlume,
    makeLinearGrad(ctx, -0.42, -1.44, 0.26, -0.92, acL, acM, acS),
    null,
    0
  );
  if (!flash) {
    ctx.save();
    ctx.beginPath();
    tracePlume(ctx);
    ctx.clip();
    for (const ax of [-0.30, -0.14, 0.02, 0.16]) {
      inkLine(ctx, [[ax + plumeSway * 0.5, -1.44], [ax * 0.65, -0.94]], INK_SOFT, 0.02);
    }
    ctx.restore();
  }
  pathFillStroke(ctx, tracePlume, null, INK, 0.044);

  // Dark-bronze crest clasp
  shadedPoly(ctx, [[-0.22, -0.98], [0.16, -0.98], [0.14, -0.88], [-0.20, -0.88]], brL, brM, brS, INK, 0.032);

  // Armored strategist helm
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.36, -0.46);
      c.lineTo(-0.32, -0.86);
      c.quadraticCurveTo(-0.04, -1.04, 0.22, -0.86);
      c.lineTo(0.28, -0.62);
      c.lineTo(0.18, -0.42);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.34, -0.98, 0.28, -0.42, irL, cpM, irS),
    INK,
    0.052
  );

  // Angular recessed command visor
  poly(ctx, [[-0.14, -0.76], [0.24, -0.72], [0.23, -0.63], [-0.12, -0.66]], flash ? '#ffffff' : '#090b12', INK, 0.024);
  if (!flash && !recovery) {
    poly(ctx, [[-0.08, -0.735], [0.20, -0.705], [0.19, -0.66], [-0.07, -0.682]], acM, null, 0);
    poly(ctx, [[0.02, -0.72], [0.16, -0.705], [0.16, -0.678], [0.02, -0.69]], acL, null, 0);
  }
}

function drawArmoredHull(ctx, enraged, flash) {
  const [cpL, cpM, cpS] = flashRamp(flash, ...CRIMSON_PLATE);
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [acL, acM] = flashRamp(flash, ...EMBER_RAGE);

  // Heavy forged iron bow ram spur
  shadedPoly(ctx, [[0.72, 0.04], [1.06, 0.36], [0.80, 0.44], [0.68, 0.36]], irL, irM, irS, INK, 0.046);

  // Main armored crimson-steel siege carriage hull
  pathFillStroke(
    ctx,
    traceHull,
    makeLinearGrad(ctx, -0.90, -0.40, 0.84, 0.44, cpL, cpM, cpS),
    null,
    0
  );

  ctx.save();
  ctx.beginPath();
  traceHull(ctx);
  ctx.clip();

  if (!flash) {
    // Cool rear/side armor plate partition
    poly(ctx, [[-0.96, -0.42], [-0.40, -0.42], [-0.36, 0.44], [-0.96, 0.44]], 'rgba(12, 8, 18, 0.36)', null, 0);
    // Horizontal aged-bronze belt trim
    shadedPoly(ctx, [[-0.94, 0.16], [0.84, 0.16], [0.84, 0.28], [-0.94, 0.28]], brL, brM, brS, INK, 0.028);
    // Crisp top bevel highlight
    inkLine(ctx, [[-0.86, -0.32], [0.38, -0.36], [0.72, -0.02]], 'rgba(244, 152, 174, 0.38)', 0.024);

    // 6 rivets across armor plates
    for (const [rx, ry] of [[-0.78, -0.22], [-0.52, -0.22], [-0.78, 0.06], [-0.52, 0.06], [0.42, 0.02], [0.62, 0.06]]) {
      metalRivet(ctx, rx, ry, 0.026, brL);
    }

    // Glowing furnace fissures when ENRAGED
    if (enraged) {
      inkLine(ctx, [[-0.30, -0.18], [-0.14, 0.04], [-0.26, 0.28]], acM, 0.036);
      inkLine(ctx, [[-0.30, -0.18], [-0.14, 0.04], [-0.26, 0.28]], acL, 0.016);
      inkLine(ctx, [[0.32, -0.26], [0.46, -0.04], [0.34, 0.14]], acM, 0.032);
      inkLine(ctx, [[0.32, -0.26], [0.46, -0.04], [0.34, 0.14]], acL, 0.014);
    }
  }
  ctx.restore();

  pathFillStroke(ctx, traceHull, null, INK, 0.056);
}

function drawTreadsAndCogWheels(ctx, treadPhase, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [imL, imM, imS] = flashRamp(flash, ...IRON_MID);
  const [brL, brM] = flashRamp(flash, ...BRONZE);

  // Outer armored track housing
  const traceTread = (c) => {
    c.moveTo(-0.84, 0.34);
    c.lineTo(0.76, 0.34);
    c.quadraticCurveTo(1.00, 0.36, 0.98, 0.62);
    c.quadraticCurveTo(0.96, 0.88, 0.72, 0.88);
    c.lineTo(-0.80, 0.88);
    c.quadraticCurveTo(-1.04, 0.86, -1.02, 0.60);
    c.quadraticCurveTo(-1.00, 0.36, -0.84, 0.34);
    c.closePath();
  };

  pathFillStroke(ctx, traceTread, makeLinearGrad(ctx, -1.02, 0.34, 0.98, 0.88, irL, irM, '#0a0d14'), INK, 0.056);

  // Moving tread cleat blocks along bottom & top runs (clearly distinct between CHASE:0 & CHASE:1!)
  if (!flash) {
    const shift = ((treadPhase / (Math.PI * 2)) % 1 + 1) % 1;
    const step = 0.24;
    for (let x = -0.82 + shift * step; x <= 0.76; x += step) {
      poly(ctx, [[x - 0.05, 0.87], [x + 0.05, 0.87], [x + 0.04, 0.93], [x - 0.04, 0.93]], imM, INK, 0.022);
    }
    for (let x = 0.74 - shift * step; x >= -0.80; x -= step) {
      poly(ctx, [[x - 0.04, 0.31], [x + 0.04, 0.31], [x + 0.05, 0.36], [x - 0.05, 0.36]], imL, INK, 0.02);
    }
  }

  // 4 rotating cogged steel siege wheels
  const wheelXs = [-0.68, -0.24, 0.20, 0.64];
  const wy = 0.62;
  const wr = 0.19;

  for (let i = 0; i < wheelXs.length; i++) {
    const wx = wheelXs[i];
    ctx.save();
    ctx.translate(wx, wy);
    ctx.rotate(treadPhase + i * 0.55);

    ctx.beginPath();
    ctx.arc(0, 0, wr, 0, Math.PI * 2);
    ctx.fillStyle = makeLinearGrad(ctx, -wr, -wr, wr, wr, imL, imM, imS);
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.04;
    ctx.stroke();

    if (!flash) {
      // Rotating spoke crossbars
      for (let s = 0; s < 3; s++) {
        const a = (s * Math.PI) / 3;
        inkLine(ctx, [[Math.cos(a) * -wr * 0.82, Math.sin(a) * -wr * 0.82], [Math.cos(a) * wr * 0.82, Math.sin(a) * wr * 0.82]], INK, 0.032);
      }
      // Bronze wheel hubcap
      ctx.beginPath();
      ctx.arc(0, 0, 0.068, 0, Math.PI * 2);
      ctx.fillStyle = makeLinearGrad(ctx, -0.06, -0.06, 0.06, 0.06, brL, brM, '#422c10');
      ctx.fill();
      ctx.strokeStyle = INK;
      ctx.lineWidth = 0.026;
      ctx.stroke();
    }

    ctx.restore();
  }

  // Connecting armored steel side bar
  if (!flash) {
    inkLine(ctx, [[-0.68, wy], [0.64, wy]], 'rgba(182, 194, 214, 0.36)', 0.032);
  }
}

function drawSiegeMortar(ctx, wind, strike, recovery, enraged, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...IRON_DARK);
  const [cpL, cpM, cpS] = flashRamp(flash, ...CRIMSON_PLATE);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [acL, acM, acS] = flashRamp(flash, ...(enraged ? EMBER_RAGE : EMBER_GOLD));
  const [smL, smM, smS] = flashRamp(flash, ...SMOKE);

  const angle = wind ? -0.40 : (recovery ? 0.14 : (strike ? -0.04 : -0.08));
  const recoil = strike ? -0.18 : (wind ? -0.04 : 0);

  ctx.save();
  ctx.translate(0.04, -0.02);
  ctx.rotate(angle);

  // Bronze elevating gear ring behind breech
  ctx.beginPath();
  ctx.arc(-0.08, 0.08, 0.28, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, -0.34, -0.18, 0.18, 0.34, brL, brM, brS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.042;
  ctx.stroke();
  if (!flash) {
    for (let g = 0; g < 8; g++) {
      const a = (g * Math.PI) / 4;
      inkLine(ctx, [[-0.08 + Math.cos(a) * 0.20, 0.08 + Math.sin(a) * 0.20], [-0.08 + Math.cos(a) * 0.28, 0.08 + Math.sin(a) * 0.28]], INK_SOFT, 0.024);
    }
  }

  // Heavy breech block
  shadedPoly(
    ctx,
    [[-0.44 + recoil * 0.4, -0.26], [0.22 + recoil * 0.4, -0.32], [0.34 + recoil * 0.4, 0.28], [-0.44 + recoil * 0.4, 0.26]],
    irL, irM, irS, INK, 0.052
  );

  // Forged mortar barrel (flared siege mouth, 100% clipped!)
  const bx0 = 0.12 + recoil;
  const bx1 = 1.18 + recoil;
  const traceBarrel = (c) => {
    c.moveTo(bx0, -0.25);
    c.lineTo(bx1 - 0.14, -0.36);
    c.lineTo(bx1, -0.32);
    c.lineTo(bx1, 0.32);
    c.lineTo(bx1 - 0.14, 0.36);
    c.lineTo(bx0, 0.25);
    c.closePath();
  };

  pathFillStroke(ctx, traceBarrel, makeLinearGrad(ctx, bx0, -0.36, bx0, 0.36, cpL, cpM, cpS), null, 0);

  ctx.save();
  ctx.beginPath();
  traceBarrel(ctx);
  ctx.clip();

  if (!flash) {
    // Cool lower cylinder shadow
    poly(ctx, [[bx0 - 0.04, 0.04], [bx1 + 0.04, 0.04], [bx1 + 0.04, 0.40], [bx0 - 0.04, 0.40]], 'rgba(12, 8, 16, 0.42)', null, 0);
    // Crisp top steel sheen
    inkLine(ctx, [[bx0 + 0.06, -0.18], [bx1 - 0.12, -0.26]], 'rgba(248, 178, 196, 0.45)', 0.032);
    // Twin reinforcing aged-bronze barrel hoops
    for (const hx of [bx0 + 0.22, bx0 + 0.62]) {
      shadedPoly(ctx, [[hx - 0.05, -0.38], [hx + 0.05, -0.38], [hx + 0.05, 0.38], [hx - 0.05, 0.38]], brL, brM, brS, INK, 0.028);
    }
    // Flanged soot-darkened muzzle ring
    shadedPoly(ctx, [[bx1 - 0.14, -0.38], [bx1 + 0.02, -0.38], [bx1 + 0.02, 0.38], [bx1 - 0.14, 0.38]], irL, irM, irS, INK, 0.032);
    // Glowing heat fissure when ENRAGED
    if (enraged) {
      inkLine(ctx, [[bx0 + 0.28, -0.06], [bx0 + 0.56, 0.04]], acL, 0.034);
    }
  }
  ctx.restore();

  pathFillStroke(ctx, traceBarrel, null, INK, 0.056);

  // Dark muzzle bore opening + internal ember / cooling smoke
  ctx.beginPath();
  ctx.ellipse(bx1 - 0.03, 0, 0.08, 0.24, 0, 0, Math.PI * 2);
  ctx.fillStyle = flash ? '#ffffff' : '#09070c';
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.036;
  ctx.stroke();

  if (!flash) {
    if (recovery) {
      // Inked cooling smoke puffs drifting from the exhausted barrel
      for (const sf of [{ x: bx1 + 0.14, y: -0.08, r: 0.13 }, { x: bx1 + 0.32, y: -0.22, r: 0.17 }]) {
        ctx.beginPath();
        ctx.arc(sf.x, sf.y, sf.r, 0, Math.PI * 2);
        ctx.fillStyle = makeLinearGrad(ctx, sf.x - sf.r, sf.y - sf.r, sf.x + sf.r, sf.y + sf.r, smL, smM, smS);
        ctx.fill();
        ctx.strokeStyle = INK;
        ctx.lineWidth = 0.032;
        ctx.stroke();
      }
    } else if (strike) {
      // Crisp geometric muzzle blast (zero blurry AI halos! Strictly <= X=1.88!)
      poly(
        ctx,
        [[bx1 - 0.02, -0.24], [bx1 + 0.44, -0.34], [bx1 + 0.28, -0.11], [bx1 + 0.72, 0.00], [bx1 + 0.28, 0.11], [bx1 + 0.42, 0.34], [bx1 - 0.02, 0.24]],
        makeLinearGrad(ctx, bx1, 0, bx1 + 0.72, 0, acS, acM, acL),
        INK,
        0.034
      );
      poly(
        ctx,
        [[bx1, -0.13], [bx1 + 0.46, 0.00], [bx1, 0.13]],
        '#fff9db',
        null,
        0
      );
    } else {
      // Contained inner bore ember glow (brighter on WINDUP & ENRAGED)
      const boreW = wind ? 0.065 : 0.042;
      const boreH = wind ? 0.20 : 0.13;
      ctx.beginPath();
      ctx.ellipse(bx1 - 0.02, 0, boreW, boreH, 0, 0, Math.PI * 2);
      ctx.fillStyle = wind ? acL : acM;
      ctx.fill();
    }
  }

  ctx.restore();
}

export const animationFrequency = 0.14;

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const enraged = !dead && !!e.enraged;
  const wind = !dead && e.actionState === 'WINDUP';
  const strike = !dead && e.actionState === 'STRIKE';
  const recovery = !dead && e.actionState === 'RECOVERY';

  const phase = dead ? 0 : fc * animationFrequency;
  const rumble = (dead || recovery) ? 0 : Math.sin(phase * 2) * 0.022;
  const plumeSway = dead ? 0 : Math.sin(phase - 0.5) * 0.09;
  const hullTilt = strike ? -0.06 : (wind ? -0.04 : (recovery ? 0.02 : 0));

  beginSkin(ctx, e);

  // Rear exhaust stack & tactical banner
  ctx.save();
  ctx.translate(0, rumble);
  drawRearPennantAndStack(ctx, plumeSway, enraged, wind, recovery, flash);

  // Strategist captain visible in hatch above the hull
  ctx.save();
  ctx.rotate(hullTilt);
  drawCaptain(ctx, plumeSway, enraged, recovery, flash);
  drawArmoredHull(ctx, enraged, flash);
  ctx.restore();
  ctx.restore();

  // Articulated treads & 4 rotating cogwheels stay grounded
  drawTreadsAndCogWheels(ctx, phase, flash);

  // Heavy forged siege mortar-cannon in foreground
  ctx.save();
  ctx.translate(0, rumble);
  drawSiegeMortar(ctx, wind, strike, recovery, enraged, flash);
  ctx.restore();

  endSkin(ctx);
}
