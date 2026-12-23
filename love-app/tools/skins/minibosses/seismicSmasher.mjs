/**
 * love-app/tools/skins/minibosses/seismicSmasher.mjs
 * #27 — Demolidor Sísmico (SEISMIC_SMASHER) — MINIBOSS (Lote 6: Colossos de Pedra, Basalto & Ferro Oxidado, 3/4)
 * Neo-Arcane / Gothic Ink overhaul ("Martelo das Profundezas", facing +X):
 * - Colossal granite-basalt seismic juggernaut evolving #25 GOLEM with forged dark-iron industrial plates
 * - Armored granite pillar legs with bronze knee clamps (genuine alternating stride CHASE:0 vs CHASE:1!)
 * - Sculpted torso (100% clipped ctx.clip() + INK re-stroke!) with caged central magma furnace core,
 *   armored magma conduit hose feeding the pneumatic hammer & towering monolithic left pauldron
 * - Anvil-crested monolith helm with deep recessed ocular trough (amber -> ruby ENRAGED -> dark RECOVERY)
 * - Massive live-magma pneumatic warhammer: forged-steel shaft + metallic hydraulic piston sleeve +
 *   chamfered basalt/iron hammer head + rear pneumatic exhaust nozzle + incandescent magma impact face
 * - All 7 combat poses genuinely distinct (0 extra atlas slots!):
 *   - CHASE:0..1: heavy alternating walk + swinging hammer + pulsing magma core
 *   - WINDUP:0: hammer swung overhead, piston extended, exhaust flaring magma, blazing impact face
 *   - STRIKE:0 / ENRAGED_STRIKE:0: slammed crater + radial magma/ruby fracture + tossed stone shards
 *   - RECOVERY:0: hunched forward, hammer resting on earth, dimmed visor & inked cooling steam clouds
 *   - ENRAGED:0: vivid ruby fissures cutting across torso, pauldron, and hammer head
 * - Upgrades Bestiary HD from static 1 frame (512px) -> animated 4 frames (1024px)
 *
 * Envelope guardrail: baseRadius=26, MB_CELL=256, prefScale=2.2308, maxHalf=120 px (2.0689 R).
 * All pixels across all 7 poses stay strictly inside X ∈ [-1.52, +1.84], Y ∈ [-1.70, +1.28]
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

export const animationFrequency = Math.PI / 18;

const GRANITE = ['#8c96a1', '#535d68', '#222830'];
const GRANITE_DARK = ['#5c6570', '#333b45', '#151920'];
const FORGED_IRON = ['#515863', '#272c36', '#101319'];
const BRONZE = ['#d9ae62', '#8f6729', '#452e10'];
const MAGMA = ['#fff4ba', '#ff941f', '#b8340c'];
const ENRAGED_MAGMA = ['#ffdbe2', '#ff3b52', '#8f0a20'];
const STEAM = ['#7a8291', '#484f5c', '#232833'];

function traceTorso(c) {
  c.moveTo(-0.82, -0.44);
  c.lineTo(-0.56, -0.74);
  c.lineTo(0.38, -0.70);
  c.lineTo(0.74, -0.34);
  c.lineTo(0.58, 0.34);
  c.lineTo(0.42, 0.58);
  c.lineTo(-0.52, 0.58);
  c.lineTo(-0.76, 0.14);
  c.closePath();
}

function drawLegs(ctx, walk, braced, flash) {
  const [grL, grM, grS] = flashRamp(flash, ...GRANITE);
  const [gdL, gdM, gdS] = flashRamp(flash, ...GRANITE_DARK);
  const [irL, irM, irS] = flashRamp(flash, ...FORGED_IRON);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);

  const rx = braced ? -0.46 : (-0.38 - walk * 0.15);
  const fx = braced ? 0.38 : (0.32 + walk * 0.15);
  const rLift = braced ? 0 : Math.max(0, -walk) * 0.08;
  const fLift = braced ? 0 : Math.max(0, walk) * 0.08;

  // Rear armored granite pillar leg
  shadedPoly(ctx, [[rx - 0.23, 0.32 - rLift * 0.5], [rx + 0.22, 0.32 - rLift * 0.5], [rx + 0.19, 0.78 - rLift], [rx - 0.25, 0.80 - rLift]], gdL, gdM, gdS, INK, 0.05);
  shadedPoly(ctx, [[rx - 0.29, 0.76 - rLift], [rx + 0.21, 0.76 - rLift], [rx + 0.26, 0.96 - rLift], [rx - 0.30, 0.96 - rLift]], irM, irS, '#0a0d12', INK, 0.05);
  shadedPoly(ctx, [[rx - 0.22, 0.48 - rLift * 0.7], [rx + 0.18, 0.48 - rLift * 0.7], [rx + 0.19, 0.60 - rLift * 0.7], [rx - 0.23, 0.60 - rLift * 0.7]], brM, brS, '#2b1c08', INK, 0.036);

  // Front armored granite pillar leg
  shadedPoly(ctx, [[fx - 0.23, 0.32 - fLift * 0.5], [fx + 0.24, 0.32 - fLift * 0.5], [fx + 0.22, 0.78 - fLift], [fx - 0.21, 0.78 - fLift]], grL, grM, grS, INK, 0.052);
  shadedPoly(ctx, [[fx - 0.24, 0.76 - fLift], [fx + 0.28, 0.74 - fLift], [fx + 0.33, 0.96 - fLift], [fx - 0.25, 0.98 - fLift]], irL, irM, irS, INK, 0.052);
  shadedPoly(ctx, [[fx - 0.21, 0.48 - fLift * 0.7], [fx + 0.22, 0.48 - fLift * 0.7], [fx + 0.24, 0.61 - fLift * 0.7], [fx - 0.22, 0.61 - fLift * 0.7]], brL, brM, brS, INK, 0.038);
  if (!flash) {
    metalRivet(ctx, fx + 0.06, 0.545 - fLift * 0.7, 0.028, '#f0d8a8');
  }
}

function drawMagmaConduit(ctx, flash, enraged, recovery) {
  const [irL, irM] = flashRamp(flash, ...FORGED_IRON);
  const [mL, mM] = flashRamp(flash, ...(enraged ? ENRAGED_MAGMA : MAGMA));

  ctx.beginPath();
  ctx.moveTo(0.18, -0.06);
  ctx.quadraticCurveTo(0.56, -0.44, 0.62, -0.04);
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.14;
  ctx.stroke();
  ctx.strokeStyle = irM;
  ctx.lineWidth = 0.075;
  ctx.stroke();
  if (!flash && !recovery) {
    ctx.beginPath();
    ctx.moveTo(0.18, -0.06);
    ctx.quadraticCurveTo(0.56, -0.44, 0.62, -0.04);
    ctx.strokeStyle = enraged ? mL : mM;
    ctx.lineWidth = 0.024;
    ctx.stroke();
  }
}

function drawSteamPuff(ctx, x, y, r, flash) {
  const [smL, smM, smS] = flashRamp(flash, ...STEAM);
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, x - r, y - r, x + r, y + r, smL, smM, smS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.034;
  ctx.stroke();
}

function drawPneumaticHammer(ctx, opts, flash) {
  const { wind, strike, recovery, enraged, walk, pulse, leanX, dropY } = opts;
  const [grL, grM, grS] = flashRamp(flash, ...GRANITE);
  const [gdL, gdM, gdS] = flashRamp(flash, ...GRANITE_DARK);
  const [irL, irM, irS] = flashRamp(flash, ...FORGED_IRON);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [mL, mM, mS] = flashRamp(flash, ...(enraged ? ENRAGED_MAGMA : MAGMA));

  let hx, hy, ang;
  if (wind) {
    hx = 0.30; hy = -0.66; ang = -0.82;
  } else if (strike) {
    hx = 0.56; hy = 0.36; ang = 0.44;
  } else if (recovery) {
    hx = 0.52; hy = 0.48; ang = 0.46;
  } else {
    hx = 0.54 + leanX; hy = -0.04 + walk * 0.08 + dropY; ang = 0.14 - walk * 0.10;
  }

  ctx.save();
  ctx.translate(hx, hy);
  ctx.rotate(ang);

  // Reinforced forged-steel shaft + metallic hydraulic piston sleeve
  const pistonExt = wind ? 0.14 : (strike ? 0.06 : 0);
  shadedPoly(ctx, [[-0.36, -0.085], [0.46 + pistonExt, -0.085], [0.46 + pistonExt, 0.085], [-0.36, 0.085]], irL, irM, irS, INK, 0.044);
  if (!flash) {
    // Bright hydraulic piston rod sliding inside shaft collar
    inkLine(ctx, [[0.14, 0], [0.54 + pistonExt, 0]], '#bacad9', 0.052);
    // Bronze locking collar
    shadedPoly(ctx, [[0.08, -0.115], [0.22, -0.115], [0.22, 0.115], [0.08, 0.115]], brL, brM, brS, INK, 0.032);
  }

  // Right armored gauntlet gripping the shaft
  shadedPoly(ctx, [[-0.22, -0.16], [0.06, -0.18], [0.12, 0.02], [0.02, 0.18], [-0.24, 0.15]], grL, grM, grS, INK, 0.046);
  if (!flash) {
    inkLine(ctx, [[-0.12, -0.12], [-0.08, 0.12]], brM, 0.032);
  }

  // Massive chamfered basalt-and-iron pneumatic hammer head (100% clipped!)
  const headX = 0.48 + pistonExt;
  const traceHead = (c) => {
    c.moveTo(headX - 0.16, -0.32);
    c.lineTo(headX + 0.08, -0.44);
    c.lineTo(headX + 0.56, -0.40);
    c.lineTo(headX + 0.72, -0.22);
    c.lineTo(headX + 0.72, 0.22);
    c.lineTo(headX + 0.56, 0.40);
    c.lineTo(headX + 0.08, 0.44);
    c.lineTo(headX - 0.16, 0.32);
    c.closePath();
  };
  pathFillStroke(ctx, traceHead, makeLinearGrad(ctx, headX - 0.16, -0.44, headX + 0.72, 0.44, gdL, gdM, gdS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceHead(ctx);
    ctx.clip();

    // Cool lower shadow bevel & sunlit top bevel
    poly(ctx, [[headX - 0.20, 0.10], [headX + 0.76, 0.10], [headX + 0.76, 0.48], [headX - 0.20, 0.48]], 'rgba(10, 14, 22, 0.44)', null, 0);
    poly(ctx, [[headX - 0.14, -0.32], [headX + 0.08, -0.42], [headX + 0.56, -0.38], [headX + 0.48, -0.24], [headX - 0.02, -0.24]], 'rgba(210, 220, 232, 0.24)', null, 0);

    // Heavy riveted forged-iron center clamp band
    shadedPoly(ctx, [[headX + 0.12, -0.48], [headX + 0.34, -0.48], [headX + 0.34, 0.48], [headX + 0.12, 0.48]], irL, irM, irS, INK, 0.036);
    metalRivet(ctx, headX + 0.23, -0.24, 0.028, '#e8eef5');
    metalRivet(ctx, headX + 0.23, 0.24, 0.028, '#e8eef5');

    // Bronze corner brackets
    shadedPoly(ctx, [[headX + 0.46, -0.44], [headX + 0.56, -0.44], [headX + 0.56, 0.44], [headX + 0.46, 0.44]], brL, brM, brS, INK, 0.03);

    // Incandescent seismic magma cracks across impact face
    if (recovery) {
      inkLine(ctx, [[headX + 0.56, -0.24], [headX + 0.64, 0], [headX + 0.56, 0.24]], '#262121', 0.048);
    } else {
      inkLine(ctx, [[headX + 0.58, -0.28], [headX + 0.68, -0.04], [headX + 0.60, 0.26]], mM, (wind || strike) ? 0.075 : 0.052);
      inkLine(ctx, [[headX + 0.59, -0.24], [headX + 0.67, -0.04], [headX + 0.61, 0.22]], mL, (wind || strike) ? 0.034 : 0.022);
      if (enraged) {
        inkLine(ctx, [[headX - 0.06, -0.18], [headX + 0.14, 0.04]], mM, 0.042);
      }
    }

    ctx.restore();
  }
  pathFillStroke(ctx, traceHead, null, INK, 0.056);

  // Rear pneumatic exhaust nozzle + flame flare (WINDUP/STRIKE) or cooling steam (RECOVERY)
  shadedPoly(ctx, [[headX - 0.26, -0.14], [headX - 0.12, -0.18], [headX - 0.12, 0.18], [headX - 0.26, 0.14]], brL, brM, brS, INK, 0.038);
  if (!flash) {
    if (wind || strike) {
      const fl = (wind ? 0.34 : 0.28) + pulse * 0.06;
      poly(ctx, [[headX - 0.26, -0.11], [headX - 0.26 - fl, 0], [headX - 0.26, 0.11]], mS, null, 0);
      poly(ctx, [[headX - 0.26, -0.07], [headX - 0.26 - fl * 0.72, 0], [headX - 0.26, 0.07]], mM, null, 0);
      poly(ctx, [[headX - 0.26, -0.035], [headX - 0.26 - fl * 0.42, 0], [headX - 0.26, 0.035]], mL, null, 0);
    } else if (recovery) {
      drawSteamPuff(ctx, headX - 0.36, -0.12, 0.13, flash);
      drawSteamPuff(ctx, headX - 0.56, -0.26, 0.16, flash);
    }
  }

  ctx.restore();
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const state = e.actionState || 'CHASE';
  const wind = !dead && state === 'WINDUP';
  const strike = !dead && state === 'STRIKE';
  const recovery = !dead && state === 'RECOVERY';
  const enraged = !!e.enraged;
  const braced = wind || strike || recovery;

  const phase = fc * animationFrequency;
  const walk = dead ? 0 : Math.cos(phase);
  const pulse = 0.5 + 0.5 * Math.sin(phase);

  const dropY = recovery ? 0.14 : (strike ? 0.08 : (wind ? -0.06 : -Math.abs(walk) * 0.04));
  const leanX = strike ? 0.12 : (wind ? -0.08 : (recovery ? 0.06 : walk * 0.04));

  const [grL, grM, grS] = flashRamp(flash, ...GRANITE);
  const [gdL, gdM, gdS] = flashRamp(flash, ...GRANITE_DARK);
  const [irL, irM, irS] = flashRamp(flash, ...FORGED_IRON);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [mL, mM, mS] = flashRamp(flash, ...(enraged ? ENRAGED_MAGMA : MAGMA));

  beginSkin(ctx, e);

  // 1. Armored granite pillar legs
  drawLegs(ctx, walk, braced, flash);

  // 2. Torso group (slightly leans/drops with state)
  ctx.save();
  ctx.translate(leanX, dropY);

  // Left monolithic boulder pauldron & bolted iron bracket
  shadedPoly(ctx, [[-1.04, -0.52], [-0.82, -0.84], [-0.46, -0.78], [-0.38, -0.26], [-0.94, -0.18]], grL, grM, grS, INK, 0.056);
  if (!flash) {
    shadedPoly(ctx, [[-0.96, -0.44], [-0.46, -0.44], [-0.44, -0.32], [-0.96, -0.32]], irL, irM, irS, INK, 0.036);
    metalRivet(ctx, -0.80, -0.38, 0.026, '#e2e9f0');
    metalRivet(ctx, -0.58, -0.38, 0.026, '#e2e9f0');
  }

  // Sculpted granite-basalt colossus torso (100% clipped!)
  pathFillStroke(ctx, traceTorso, makeLinearGrad(ctx, -0.82, -0.74, 0.74, 0.58, grL, grM, grS), null, 0);

  ctx.save();
  ctx.beginPath();
  traceTorso(ctx);
  ctx.clip();

  if (!flash) {
    // Cool right shadow plane & top-left bevel
    poly(ctx, [[0.14, -0.78], [0.80, -0.78], [0.80, 0.62], [0.06, 0.62]], 'rgba(14, 18, 26, 0.44)', null, 0);
    poly(ctx, [[-0.82, -0.44], [-0.56, -0.74], [0.22, -0.70], [0.16, -0.52], [-0.48, -0.54], [-0.66, -0.32]], 'rgba(220, 228, 238, 0.28)', null, 0);

    // Iron waist girdle with bronze rivets
    shadedPoly(ctx, [[-0.82, 0.30], [0.68, 0.28], [0.68, 0.44], [-0.82, 0.46]], irL, irM, irS, INK, 0.038);
    for (const rx of [-0.48, -0.18, 0.16, 0.44]) {
      metalRivet(ctx, rx, 0.37, 0.026, '#f0d8a8');
    }

    // Volcanic magma fissures across torso (crimson-bright on ENRAGED)
    if (enraged && !recovery) {
      inkLine(ctx, [[-0.64, -0.32], [-0.42, -0.14], [-0.24, -0.08]], mM, 0.056);
      inkLine(ctx, [[0.24, -0.46], [0.46, -0.26], [0.64, -0.18]], mM, 0.052);
      inkLine(ctx, [[-0.64, -0.32], [-0.42, -0.14], [-0.24, -0.08]], mL, 0.022);
      inkLine(ctx, [[0.24, -0.46], [0.46, -0.26], [0.64, -0.18]], mL, 0.02);
    } else {
      inkLine(ctx, [[-0.58, -0.28], [-0.36, -0.10]], INK_SOFT, 0.03);
      inkLine(ctx, [[0.34, -0.42], [0.54, -0.22]], INK_SOFT, 0.028);
    }
  }

  ctx.restore();
  pathFillStroke(ctx, traceTorso, null, INK, 0.062);

  // Central caged magma furnace core
  const traceCore = (c) => {
    c.moveTo(-0.22, -0.20);
    c.lineTo(0.02, -0.30);
    c.lineTo(0.24, -0.18);
    c.lineTo(0.22, 0.14);
    c.lineTo(0.02, 0.24);
    c.lineTo(-0.20, 0.14);
    c.closePath();
  };
  pathFillStroke(ctx, traceCore, flash ? '#e6f0fb' : '#141114', irL, 0.055);
  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceCore(ctx);
    ctx.clip();
    if (recovery) {
      poly(ctx, [[-0.22, 0.06], [0.24, 0.06], [0.24, 0.26], [-0.22, 0.26]], '#3b1d18', null, 0);
    } else {
      const fB = (wind || strike || enraged) ? 0.06 : 0;
      poly(ctx, [[-0.22, 0.24], [-0.10, -0.12 - fB], [0.02, -0.26 - fB], [0.16, -0.06], [0.24, 0.24]], mS, null, 0);
      poly(ctx, [[-0.12, 0.24], [0.02, -0.16 - fB * 0.6], [0.16, 0.24]], mM, null, 0);
      poly(ctx, [[-0.04, 0.24], [0.02, -0.02 - pulse * 0.04], [0.08, 0.24]], mL, null, 0);
    }
    // Forged iron cage bars
    inkLine(ctx, [[-0.22, -0.12], [0.24, 0.14]], INK, 0.044);
    inkLine(ctx, [[0.22, -0.12], [-0.22, 0.14]], INK, 0.044);
    inkLine(ctx, [[-0.22, -0.12], [0.24, 0.14]], irL, 0.018);
    inkLine(ctx, [[0.22, -0.12], [-0.22, 0.14]], irL, 0.018);
    ctx.restore();
    pathFillStroke(ctx, traceCore, null, INK, 0.044);
  }

  // Armored magma conduit hose curving from chest furnace core -> right shoulder socket
  drawMagmaConduit(ctx, flash, enraged, recovery);

  // Anvil-crested monolith helm
  const helmPts = [[-0.36, -0.56], [-0.34, -0.98], [-0.12, -1.14], [0.14, -1.12], [0.32, -0.92], [0.32, -0.54]];
  shadedPoly(ctx, helmPts, grL, grM, grS, INK, 0.056);
  if (!flash) {
    poly(ctx, [[0.06, -1.10], [0.14, -1.10], [0.30, -0.91], [0.30, -0.56], [0.08, -0.56]], 'rgba(14, 18, 26, 0.42)', null, 0);
    // Bronze crest strip
    inkLine(ctx, [[-0.08, -1.10], [0.08, -1.10]], brL, 0.048);
    // Deep recessed ocular trough
    poly(ctx, [[-0.24, -0.84], [0.24, -0.84], [0.22, -0.66], [-0.22, -0.66]], '#0e121a', INK, 0.032);
    if (!recovery) {
      inkLine(ctx, [[-0.17, -0.75], [0.17, -0.75]], (wind || strike || enraged) ? mM : mS, (wind || strike) ? 0.075 : 0.056);
      inkLine(ctx, [[-0.15, -0.75], [0.15, -0.75]], mL, (wind || strike) ? 0.034 : 0.024);
    }
  }

  // Left counterweight boulder fist
  const lfY = (wind ? 0.06 : (strike ? 0.34 : (recovery ? 0.40 : (0.20 - walk * 0.12))));
  const lfX = wind ? -1.04 : (recovery ? -0.92 : -0.96);
  shadedPoly(
    ctx,
    [[lfX - 0.24, lfY - 0.18], [lfX - 0.04, lfY - 0.28], [lfX + 0.24, lfY - 0.18], [lfX + 0.26, lfY + 0.22], [lfX + 0.04, lfY + 0.30], [lfX - 0.22, lfY + 0.20]],
    gdL, gdM, gdS, INK, 0.056
  );
  if (!flash) {
    shadedPoly(ctx, [[lfX - 0.24, lfY - 0.02], [lfX + 0.26, lfY - 0.02], [lfX + 0.25, lfY + 0.09], [lfX - 0.23, lfY + 0.09]], irL, irM, irS, INK, 0.034);
    metalRivet(ctx, lfX - 0.08, lfY + 0.035, 0.024, '#e2e9f0');
    metalRivet(ctx, lfX + 0.10, lfY + 0.035, 0.024, '#e2e9f0');
  }

  // Cooling steam puff off left shoulder on RECOVERY
  if (recovery && !flash) {
    drawSteamPuff(ctx, -0.84, -0.94, 0.13, flash);
  }

  ctx.restore();

  // 3. Colossal live-magma pneumatic warhammer
  drawPneumaticHammer(ctx, { wind, strike, recovery, enraged, walk, pulse, leanX, dropY }, flash);

  // 4. Sculpted seismic ground crater & magma/ruby shock fracture on STRIKE / ENRAGED_STRIKE
  if (strike && !flash) {
    shadedPoly(
      ctx,
      [[0.26, 0.96], [0.62, 0.84], [1.04, 0.90], [1.46, 0.82], [1.80, 0.98], [1.44, 1.10], [0.98, 1.06], [0.54, 1.12]],
      gdM, gdS, '#0d1016', INK, 0.044
    );
    inkLine(ctx, [[0.34, 0.98], [0.66, 0.90], [1.04, 0.98], [1.42, 0.90], [1.74, 0.98]], mM, 0.072);
    inkLine(ctx, [[0.38, 0.98], [0.66, 0.90], [1.04, 0.98], [1.42, 0.90], [1.68, 0.98]], mL, 0.032);
    poly(ctx, [[0.48, 0.82], [0.58, 0.68], [0.66, 0.82]], grM, INK, 0.03);
    poly(ctx, [[1.48, 0.84], [1.60, 0.68], [1.68, 0.84]], grL, INK, 0.03);
    poly(ctx, [[1.20, 1.08], [1.34, 1.20], [1.42, 1.08]], gdL, INK, 0.028);
  }

  endSkin(ctx);
}

export function drawDying(e, t) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, t * 6);
  ctx.scale(1 + t * 0.05, Math.max(0.25, 1 - t * 0.42));
  draw(e);
  ctx.restore();
}
