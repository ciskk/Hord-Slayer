/**
 * love-app/tools/skins/minibosses/fireIncinerator.mjs
 * #24 — Incinerador Instável (FIRE_INCINERATOR) — MINIBOSS (Lote 5 Finale: Forja, Autômatos & Fogo Industrial)
 * Neo-Arcane / Gothic Ink overhaul (living sulfur pressure boiler facing +X):
 * - Cohesive colossal big-brother silhouette to FORGE_PYREGUARD (#22): burnished forged copper-iron,
 *   dark cast iron, aged bronze trim, heavy riveted weld seams & glowing overpressure cracks
 * - Heavy articulated foundry legs with bronze knee guards (CHASE:0 vs CHASE:1 gait, braced on attacks)
 * - Tall riveted rear exhaust chimney with bronze collar:
 *   - CHASE: subtle pulsing ember spark
 *   - WINDUP / STRIKE / FLAME / ENRAGED: crisp 2-layer chimney purge flame
 *   - RECOVERY: 2 crisp inked dark cooling smoke puffs
 * - Recessed furnace chest grate exposing 3 sculpted layers of live furnace fire (amber -> ruby ENRAGED -> dim RECOVERY)
 * - Embedded domed furnace-mask boiler helm (faithful to "caldeira de pressão humana")
 * - Upper bronze dial pressure gauge pinned in red danger zone + lower welded/bolted side valve wheel
 * - Segmented armored fuel hose feeding the bronze swivel mount socket at (0.22, 0.04)
 * - Split Chassis + 360° Live Incinerator Nozzle support:
 *   - drawBody(e) renders ONLY the boiler chassis + empty swivel socket at (0.22, 0.04)
 *   - drawNozzle(ctx, e, fc, flash) is replicated 1:1 in love-app/src/render/hordeRenderer.lua
 * - Upgrades Bestiary HD from static 1 frame (512px) -> animated 4 frames (1024px)
 *
 * Envelope guardrail: baseRadius=20, MB_CELL=256, prefScale=2.6, maxHalf=120 px (2.3077 R).
 * All pixels across all 10 frames (CHASE:0..1, WINDUP, STRIKE, RECOVERY, ENRAGED, ENRAGED_STRIKE,
 * FLAME, BODY:0..1) stay strictly inside X ∈ [-1.20, +2.04], Y ∈ [-2.04, +1.15] so scaleFactor=2.6 locks uniformly.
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

const BOILER_COPPER = ['#c4622a', '#7c3314', '#381509'];
const CAST_IRON = ['#4e5661', '#272d36', '#10141a'];
const BRONZE = ['#e0b464', '#9e6f2c', '#4a3110'];
const NAPALM_FIRE = ['#fff6c4', '#ff8e1f', '#bd2b0c'];
const ENRAGED_FIRE = ['#ffe0e6', '#ff3b52', '#8f0a20'];
const SMOKE = ['#6c7382', '#3f4552', '#1e222b'];

function traceBoiler(c) {
  c.moveTo(-0.82, -0.56);
  c.lineTo(-0.56, -0.82);
  c.lineTo(0.46, -0.80);
  c.lineTo(0.74, -0.44);
  c.lineTo(0.68, 0.44);
  c.lineTo(0.44, 0.66);
  c.lineTo(-0.58, 0.66);
  c.lineTo(-0.88, 0.34);
  c.closePath();
}

function drawLegs(ctx, walk, braced, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...CAST_IRON);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);

  const bx = braced ? -0.38 : (-0.26 - walk * 0.14);
  const fx = braced ? 0.28 : (0.18 + walk * 0.14);
  const bLift = braced ? 0 : Math.max(0, -walk) * 0.06;
  const fLift = braced ? 0 : Math.max(0, walk) * 0.06;

  // Rear heavy leg
  shadedPoly(
    ctx,
    [[bx - 0.18, 0.46 - bLift * 0.5], [bx + 0.18, 0.46 - bLift * 0.5], [bx + 0.17, 0.90 - bLift], [bx - 0.22, 0.90 - bLift]],
    irM, irS, '#0a0d12', INK, 0.048
  );
  shadedPoly(
    ctx,
    [[bx - 0.25, 0.86 - bLift], [bx + 0.18, 0.86 - bLift], [bx + 0.28, 1.06 - bLift], [bx - 0.28, 1.06 - bLift]],
    irS, '#12161d', '#07090d', INK, 0.048
  );
  // Front heavy leg
  shadedPoly(
    ctx,
    [[fx - 0.18, 0.46 - fLift * 0.5], [fx + 0.20, 0.46 - fLift * 0.5], [fx + 0.18, 0.90 - fLift], [fx - 0.20, 0.90 - fLift]],
    irL, irM, irS, INK, 0.05
  );
  shadedPoly(
    ctx,
    [[fx - 0.22, 0.86 - fLift], [fx + 0.22, 0.86 - fLift], [fx + 0.34, 1.06 - fLift], [fx - 0.24, 1.06 - fLift]],
    irL, irM, irS, INK, 0.05
  );
  // Forged bronze knee guards
  shadedPoly(
    ctx,
    [[bx - 0.17, 0.52 - bLift * 0.5], [bx + 0.16, 0.52 - bLift * 0.5], [bx + 0.18, 0.65 - bLift * 0.5], [bx - 0.19, 0.65 - bLift * 0.5]],
    brM, brS, '#2b1c08', INK, 0.036
  );
  shadedPoly(
    ctx,
    [[fx - 0.16, 0.52 - fLift * 0.5], [fx + 0.19, 0.52 - fLift * 0.5], [fx + 0.23, 0.66 - fLift * 0.5], [fx - 0.18, 0.66 - fLift * 0.5]],
    brL, brM, brS, INK, 0.04
  );
  if (!flash) {
    metalRivet(ctx, fx + 0.02, 0.59 - fLift * 0.5, 0.028, '#f5d999');
  }
}

function drawChimney(ctx, wind, firing, recovery, enraged, pulse, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...CAST_IRON);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [fL, fM, fS] = flashRamp(flash, ...(enraged ? ENRAGED_FIRE : NAPALM_FIRE));
  const [smL, smM, smS] = flashRamp(flash, ...SMOKE);

  // Tall riveted cast-iron exhaust stack
  shadedPoly(
    ctx,
    [[-0.64, -1.44], [-0.30, -1.44], [-0.26, -0.74], [-0.68, -0.74]],
    irL, irM, irS, INK, 0.048
  );
  if (!flash) {
    inkLine(ctx, [[-0.62, -1.16], [-0.29, -1.16]], INK, 0.032);
    inkLine(ctx, [[-0.63, -0.96], [-0.28, -0.96]], INK, 0.032);
  }
  // Flared bronze collar
  shadedPoly(
    ctx,
    [[-0.70, -1.56], [-0.24, -1.56], [-0.26, -1.42], [-0.68, -1.42]],
    brL, brM, brS, INK, 0.044
  );

  if (!flash) {
    if (recovery) {
      // Crisp inked dark cooling smoke puffs drifting up-left
      for (const pf of [
        { x: -0.62, y: -1.72, r: 0.14 },
        { x: -0.84, y: -1.86, r: 0.16 },
      ]) {
        ctx.beginPath();
        ctx.arc(pf.x, pf.y, pf.r, 0, Math.PI * 2);
        ctx.fillStyle = makeLinearGrad(ctx, pf.x - pf.r, pf.y - pf.r, pf.x + pf.r, pf.y + pf.r, smL, smM, smS);
        ctx.fill();
        ctx.strokeStyle = INK;
        ctx.lineWidth = 0.034;
        ctx.stroke();
      }
    } else if (wind || firing || enraged) {
      // Sharp 2-layer chimney purge flame
      const h = (wind ? 0.34 : 0.28) + pulse * 0.08;
      poly(
        ctx,
        [[-0.62, -1.56], [-0.54, -1.56 - h * 0.72], [-0.47, -1.56 - h], [-0.38, -1.56 - h * 0.65], [-0.32, -1.56]],
        fS, null, 0
      );
      poly(
        ctx,
        [[-0.56, -1.56], [-0.47, -1.56 - h * 0.85], [-0.38, -1.56]],
        fM, null, 0
      );
      poly(
        ctx,
        [[-0.52, -1.56], [-0.47, -1.56 - h * 0.48], [-0.42, -1.56]],
        fL, null, 0
      );
    } else {
      // Subtle pulsing ember spark on idle chimney lip
      const h = 0.14 + pulse * 0.06;
      poly(ctx, [[-0.54, -1.56], [-0.47, -1.56 - h], [-0.40, -1.56]], fM, null, 0);
      poly(ctx, [[-0.50, -1.56], [-0.47, -1.56 - h * 0.55], [-0.44, -1.56]], fL, null, 0);
    }
  }
}

function drawArmoredHose(ctx, flash) {
  const [irL, irM, irS] = flashRamp(flash, ...CAST_IRON);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);

  // Curved armored hose connecting lower-left boiler manifold (-0.56, 0.44) -> swivel socket (0.22, 0.04)
  ctx.beginPath();
  ctx.moveTo(-0.56, 0.44);
  ctx.quadraticCurveTo(-0.14, 0.66, 0.22, 0.08);
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.20;
  ctx.stroke();

  ctx.beginPath();
  ctx.moveTo(-0.56, 0.44);
  ctx.quadraticCurveTo(-0.14, 0.66, 0.22, 0.08);
  ctx.strokeStyle = irM;
  ctx.lineWidth = 0.115;
  ctx.stroke();

  if (!flash) {
    // Segmented iron highlight ribs + bronze clamp collars along hose curve
    ctx.beginPath();
    ctx.moveTo(-0.56, 0.41);
    ctx.quadraticCurveTo(-0.14, 0.62, 0.21, 0.06);
    ctx.strokeStyle = irL;
    ctx.lineWidth = 0.04;
    ctx.stroke();

    for (const [cx, cy, ang] of [[-0.36, 0.50, 0.30], [-0.08, 0.49, -0.35], [0.11, 0.28, -0.82]]) {
      ctx.save();
      ctx.translate(cx, cy);
      ctx.rotate(ang);
      poly(ctx, [[-0.04, -0.095], [0.04, -0.095], [0.04, 0.095], [-0.04, 0.095]], brM, INK, 0.025);
      inkLine(ctx, [[-0.02, -0.07], [0.02, -0.07]], brL, 0.018);
      ctx.restore();
    }
    // Lower manifold flange
    ctx.beginPath();
    ctx.arc(-0.56, 0.44, 0.10, 0, Math.PI * 2);
    ctx.fillStyle = makeLinearGrad(ctx, -0.64, 0.36, -0.48, 0.52, brL, brM, brS);
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.036;
    ctx.stroke();
  }
}

export function drawBoilerBody(ctx, e, fc, flash) {
  const state = e.actionState || 'CHASE';
  const wind = state === 'WINDUP';
  const strike = state === 'STRIKE';
  const recovery = state === 'RECOVERY';
  const enraged = !!e.enraged;
  const firing = !!e.isFlamethrowing || strike;
  const braced = wind || firing;

  const phase = fc * animationFrequency;
  const walk = Math.cos(phase);
  const pulse = 0.5 + 0.5 * Math.sin(phase);

  const [cpL, cpM, cpS] = flashRamp(flash, ...BOILER_COPPER);
  const [irL, irM, irS] = flashRamp(flash, ...CAST_IRON);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [fL, fM, fS] = flashRamp(flash, ...(enraged ? ENRAGED_FIRE : NAPALM_FIRE));

  // 1. Heavy articulated foundry legs
  drawLegs(ctx, walk, braced, flash);

  // 2. Tall riveted rear chimney + purge flame / cooling smoke
  drawChimney(ctx, wind, firing, recovery, enraged, pulse, flash);

  // 3. Riveted burnished copper-iron & cast-iron boiler torso (100% clipped!)
  pathFillStroke(ctx, traceBoiler, makeLinearGrad(ctx, -0.88, -0.82, 0.74, 0.66, cpL, cpM, cpS), null, 0);

  ctx.save();
  ctx.beginPath();
  traceBoiler(ctx);
  ctx.clip();

  if (!flash) {
    // Deep cool-shadow rear left/bottom curve for heavy cylindrical volume
    poly(ctx, [[-0.92, -0.86], [-0.34, -0.86], [-0.28, 0.70], [-0.92, 0.70]], 'rgba(14, 16, 22, 0.52)', null, 0);
    poly(ctx, [[-0.92, 0.30], [0.78, 0.30], [0.78, 0.70], [-0.92, 0.70]], 'rgba(12, 10, 14, 0.36)', null, 0);
    // Top-left burnished copper highlight facet
    poly(ctx, [[-0.78, -0.54], [-0.54, -0.78], [0.36, -0.76], [0.42, -0.58], [-0.46, -0.60], [-0.64, -0.40]], 'rgba(242, 178, 122, 0.28)', null, 0);

    // Twin horizontal riveted cast-iron weld bands
    shadedPoly(ctx, [[-0.92, -0.50], [0.78, -0.50], [0.78, -0.36], [-0.92, -0.36]], irL, irM, irS, INK, 0.032);
    shadedPoly(ctx, [[-0.92, 0.34], [0.78, 0.34], [0.78, 0.48], [-0.92, 0.48]], irL, irM, irS, INK, 0.032);

    // Overpressure glowing cracks leaking magma/ruby light
    const crackW = (wind || firing || enraged) ? 0.044 : 0.028;
    const crackCol = recovery ? '#2b2422' : fM;
    const coreCol = recovery ? '#1c1818' : fL;
    inkLine(ctx, [[-0.58, -0.36], [-0.40, -0.14], [-0.48, 0.14], [-0.30, 0.34]], crackCol, crackW);
    inkLine(ctx, [[0.36, -0.72], [0.48, -0.48], [0.62, -0.30]], crackCol, crackW);
    inkLine(ctx, [[0.42, 0.18], [0.58, 0.34], [0.52, 0.56]], crackCol, crackW);
    if (!recovery) {
      inkLine(ctx, [[-0.58, -0.36], [-0.40, -0.14], [-0.48, 0.14], [-0.30, 0.34]], coreCol, crackW * 0.42);
      inkLine(ctx, [[0.36, -0.72], [0.48, -0.48], [0.62, -0.30]], coreCol, crackW * 0.42);
      if (enraged || wind || firing) {
        inkLine(ctx, [[0.42, 0.18], [0.58, 0.34], [0.52, 0.56]], coreCol, crackW * 0.42);
      }
    }

    // Corner rivets on boiler straps
    for (const [rx, ry] of [[-0.66, -0.43], [-0.30, -0.43], [0.22, -0.43], [0.58, -0.43], [-0.66, 0.41], [0.06, 0.41], [0.54, 0.41]]) {
      metalRivet(ctx, rx, ry, 0.03, '#f0d8a8');
    }
  }

  ctx.restore();
  pathFillStroke(ctx, traceBoiler, null, INK, 0.056);

  // 4. Recessed furnace chest grate exposing 3 layers of live furnace fire
  const traceGrate = (c) => {
    c.moveTo(-0.24, -0.26);
    c.quadraticCurveTo(0.09, -0.48, 0.42, -0.26);
    c.lineTo(0.44, 0.28);
    c.lineTo(-0.24, 0.30);
    c.closePath();
  };
  pathFillStroke(ctx, traceGrate, flash ? '#dce9f7' : '#120f12', irL, 0.065);
  pathFillStroke(ctx, traceGrate, null, INK, 0.04);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceGrate(ctx);
    ctx.clip();

    if (recovery) {
      // Smoldering dim coal bed
      poly(ctx, [[-0.24, 0.14], [0.44, 0.14], [0.44, 0.32], [-0.24, 0.32]], '#3d1c16', null, 0);
      poly(ctx, [[-0.10, 0.12], [0.10, -0.02], [0.26, 0.12], [0.40, 0.28], [-0.20, 0.28]], '#6e2816', null, 0);
    } else {
      // 3 sculpted layers of live furnace fire
      const fBoost = (wind || firing || enraged) ? 0.10 : 0;
      const sway = (pulse - 0.5) * 0.08;
      poly(
        ctx,
        [[-0.24, 0.30], [-0.14, -0.04 - fBoost], [0.04 + sway, -0.28 - fBoost], [0.20, -0.08], [0.34 - sway, -0.24 - fBoost], [0.44, 0.30]],
        fS, null, 0
      );
      poly(
        ctx,
        [[-0.14, 0.30], [-0.04, 0.02], [0.09 + sway, -0.22 - fBoost * 0.8], [0.24, 0.02], [0.36, 0.30]],
        fM, null, 0
      );
      poly(
        ctx,
        [[-0.04, 0.30], [0.08 + sway * 0.6, -0.06 - fBoost * 0.5], [0.22, 0.30]],
        fL, null, 0
      );
    }

    // Forged iron vertical & horizontal grate bars
    inkLine(ctx, [[-0.05, -0.44], [-0.05, 0.32]], INK, 0.052);
    inkLine(ctx, [[0.14, -0.44], [0.14, 0.32]], INK, 0.052);
    inkLine(ctx, [[0.30, -0.44], [0.30, 0.32]], INK, 0.052);
    inkLine(ctx, [[-0.26, -0.06], [0.46, -0.06]], INK, 0.056);
    inkLine(ctx, [[-0.05, -0.44], [-0.05, 0.32]], '#444c59', 0.02);
    inkLine(ctx, [[0.14, -0.44], [0.14, 0.32]], '#444c59', 0.02);
    inkLine(ctx, [[0.30, -0.44], [0.30, 0.32]], '#444c59', 0.02);
    inkLine(ctx, [[-0.26, -0.06], [0.46, -0.06]], '#444c59', 0.02);

    ctx.restore();
    pathFillStroke(ctx, traceGrate, null, INK, 0.044);
  }

  // 5. Embedded furnace-mask boiler helm ("caldeira de pressão humana")
  const traceHelm = (c) => {
    c.moveTo(-0.14, -0.58);
    c.lineTo(-0.10, -0.92);
    c.quadraticCurveTo(0.18, -1.08, 0.44, -0.92);
    c.lineTo(0.50, -0.58);
    c.quadraticCurveTo(0.18, -0.50, -0.14, -0.58);
    c.closePath();
  };
  pathFillStroke(ctx, traceHelm, makeLinearGrad(ctx, -0.14, -1.04, 0.50, -0.54, irL, irM, irS), INK, 0.05);
  if (!flash) {
    // Riveted bronze brow band
    inkLine(ctx, [[-0.08, -0.88], [0.42, -0.88]], brM, 0.044);
    inkLine(ctx, [[-0.06, -0.89], [0.40, -0.89]], brL, 0.018);
    // Glowing twin slotted visor slits
    const visorCol = recovery ? '#2f323a' : (wind || firing || enraged ? fL : fM);
    poly(ctx, [[0.02, -0.78], [0.42, -0.76], [0.40, -0.63], [0.00, -0.65]], '#120d10', INK, 0.028);
    inkLine(ctx, [[0.06, -0.71], [0.36, -0.70]], visorCol, 0.058);
    // Vertical iron mask cage bar splitting the visor
    inkLine(ctx, [[0.20, -0.80], [0.20, -0.61]], INK, 0.044);
    inkLine(ctx, [[0.20, -0.80], [0.20, -0.61]], '#48505e', 0.018);
    metalRivet(ctx, -0.04, -0.66, 0.024, '#cbd5e0');
    metalRivet(ctx, 0.44, -0.64, 0.024, '#cbd5e0');
  }

  // 6. Upper bronze pressure gauge (pinned in red danger zone!) & lower welded side valve wheel
  // Upper gauge
  ctx.beginPath();
  ctx.arc(-0.84, -0.24, 0.16, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, -0.98, -0.38, -0.70, -0.10, brL, brM, brS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.04;
  ctx.stroke();
  if (!flash) {
    ctx.beginPath();
    ctx.arc(-0.84, -0.24, 0.105, 0, Math.PI * 2);
    ctx.fillStyle = '#ece3cc';
    ctx.fill();
    // Red danger zone arc
    ctx.beginPath();
    ctx.arc(-0.84, -0.24, 0.085, -0.75, 0.45);
    ctx.strokeStyle = '#c92a2a';
    ctx.lineWidth = 0.035;
    ctx.stroke();
    // Vibrating needle pinned high in red
    const jiggle = recovery ? -0.9 : (0.18 + (pulse - 0.5) * 0.25 + (wind || firing ? 0.2 : 0));
    inkLine(
      ctx,
      [[-0.84, -0.24], [-0.84 + Math.cos(jiggle) * 0.085, -0.24 + Math.sin(jiggle) * 0.085]],
      INK, 0.024
    );
  }

  // Lower welded/bolted iron valve wheel
  const vx = -0.84;
  const vy = 0.22;
  ctx.beginPath();
  ctx.arc(vx, vy, 0.145, 0, Math.PI * 2);
  ctx.fillStyle = irS;
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.04;
  ctx.stroke();
  if (!flash) {
    ctx.beginPath();
    ctx.arc(vx, vy, 0.10, 0, Math.PI * 2);
    ctx.strokeStyle = '#9e2a2a';
    ctx.lineWidth = 0.036;
    ctx.stroke();
    inkLine(ctx, [[vx - 0.10, vy], [vx + 0.10, vy]], irL, 0.026);
    inkLine(ctx, [[vx, vy - 0.10], [vx, vy + 0.10]], irL, 0.026);
    // Jagged bronze weld scars locking the valve shut!
    inkLine(ctx, [[vx - 0.09, vy - 0.09], [vx + 0.02, vy - 0.02]], brL, 0.034);
    inkLine(ctx, [[vx - 0.02, vy + 0.06], [vx + 0.09, vy + 0.09]], brM, 0.034);
    if (!recovery && (wind || firing || enraged)) {
      poly(ctx, [[vx - 0.14, vy - 0.02], [vx - 0.28, vy - 0.08], [vx - 0.15, vy + 0.04]], fM, null, 0);
    }
  }

  // 7. Segmented armored fuel hose + recessed bronze swivel socket at (0.22, 0.04)
  drawArmoredHose(ctx, flash);

  ctx.beginPath();
  ctx.arc(0.22, 0.04, 0.21, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, 0.04, -0.14, 0.40, 0.22, brL, brM, brS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.044;
  ctx.stroke();
  ctx.beginPath();
  ctx.arc(0.22, 0.04, 0.11, 0, Math.PI * 2);
  ctx.fillStyle = flash ? '#eef6ff' : '#14171d';
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.03;
  ctx.stroke();
}

export function drawNozzle(ctx, e, fc, flash) {
  const state = e.actionState || 'CHASE';
  const wind = state === 'WINDUP';
  const strike = state === 'STRIKE';
  const recovery = state === 'RECOVERY';
  const enraged = !!e.enraged;
  const firing = !!e.isFlamethrowing || strike;

  const phase = fc * animationFrequency;
  const pulse = 0.5 + 0.5 * Math.sin(phase);
  const recoil = firing ? (-0.08 - 0.04 * Math.sin(fc * 0.55)) : (wind ? -0.04 : 0);

  const [irL, irM, irS] = flashRamp(flash, ...CAST_IRON);
  const [brL, brM, brS] = flashRamp(flash, ...BRONZE);
  const [fL, fM, fS] = flashRamp(flash, ...(enraged ? ENRAGED_FIRE : NAPALM_FIRE));

  ctx.save();
  ctx.translate(0.22, 0.04);

  // 1. Ribbed iron barrel jacket + thermal vent slots
  shadedPoly(
    ctx,
    [[0.10 + recoil, -0.18], [0.84 + recoil, -0.18], [0.84 + recoil, 0.18], [0.10 + recoil, 0.18]],
    irL, irM, irS, INK, 0.046
  );
  if (!flash) {
    // Reinforcing bronze barrel clamps
    for (const bx of [0.22, 0.62]) {
      shadedPoly(
        ctx,
        [[bx + recoil, -0.20], [bx + 0.09 + recoil, -0.20], [bx + 0.09 + recoil, 0.20], [bx + recoil, 0.20]],
        brL, brM, brS, INK, 0.032
      );
    }
    // Glowing central thermal vents
    const slotCol = recovery ? '#1c2028' : (wind || firing || enraged ? fM : '#8f3f18');
    for (const vx of [0.36, 0.48]) {
      ctx.fillStyle = slotCol;
      ctx.fillRect(vx + recoil, -0.065, 0.08, 0.13);
      ctx.strokeStyle = INK;
      ctx.lineWidth = 0.022;
      ctx.strokeRect(vx + recoil, -0.065, 0.08, 0.13);
    }
  }

  // 2. Flared forged bronze incinerator cone
  shadedPoly(
    ctx,
    [[0.76 + recoil, -0.19], [1.14 + recoil, -0.31], [1.14 + recoil, 0.31], [0.76 + recoil, 0.19]],
    brL, brM, brS, INK, 0.048
  );
  // Soot-darkened iron muzzle ring
  shadedPoly(
    ctx,
    [[1.06 + recoil, -0.31], [1.16 + recoil, -0.29], [1.16 + recoil, 0.29], [1.06 + recoil, 0.31]],
    irL, irM, irS, INK, 0.042
  );
  if (!flash) {
    inkLine(ctx, [[1.14 + recoil, -0.20], [1.14 + recoil, 0.20]], recovery ? '#090b0f' : fM, 0.048);
  }

  // 3. Swivel hub at (0, 0)
  ctx.beginPath();
  ctx.arc(0, 0, 0.21, 0, Math.PI * 2);
  ctx.fillStyle = makeLinearGrad(ctx, -0.18, -0.18, 0.18, 0.18, irL, irM, irS);
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.044;
  ctx.stroke();
  if (!flash) {
    ctx.beginPath();
    ctx.arc(0, 0, 0.095, 0, Math.PI * 2);
    ctx.fillStyle = makeLinearGrad(ctx, -0.08, -0.08, 0.08, 0.08, brL, brM, brS);
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.03;
    ctx.stroke();
  }

  // 4. Baked flame feedback (world X <= 2.02 strictly inside 2.3077 R!)
  if (!flash && !recovery) {
    const mx = 1.16 + recoil;
    if (firing) {
      const osc = Math.sin(fc * 0.55) * 0.08;
      // 3-layer sculpted napalm jet
      poly(
        ctx,
        [[mx, -0.18], [mx + 0.22, -0.28 - osc * 0.4], [mx + 0.64, 0], [mx + 0.22, 0.28 + osc * 0.4], [mx, 0.18]],
        fS, null, 0
      );
      poly(
        ctx,
        [[mx, -0.12], [mx + 0.18, -0.18], [mx + 0.50, 0], [mx + 0.18, 0.18], [mx, 0.12]],
        fM, null, 0
      );
      poly(
        ctx,
        [[mx, -0.07], [mx + 0.30, 0], [mx, 0.07]],
        fL, null, 0
      );
    } else if (wind) {
      // Surging pre-ignition flame tongue
      poly(ctx, [[mx, -0.15], [mx + 0.42, 0], [mx, 0.15]], fM, null, 0);
      poly(ctx, [[mx, -0.08], [mx + 0.26, 0], [mx, 0.08]], fL, null, 0);
    } else {
      // Crisp flickering pilot flame
      const plen = 0.20 + pulse * 0.05;
      poly(ctx, [[mx, -0.10], [mx + plen, 0], [mx, 0.10]], fM, null, 0);
      poly(ctx, [[mx, -0.05], [mx + plen * 0.62, 0], [mx, 0.05]], fL, null, 0);
    }
  }

  ctx.restore();
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  beginSkin(ctx, e);
  drawBoilerBody(ctx, e, fc, flash);
  drawNozzle(ctx, e, fc, flash);
  endSkin(ctx);
}

export function drawBody(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  beginSkin(ctx, e);
  drawBoilerBody(ctx, e, fc, flash);
  endSkin(ctx);
}

export function drawDying(e, t) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  const s = 1 + t * 0.16;
  ctx.scale(s, s);
  draw(e);
  ctx.restore();
}
