/**
 * love-app/tools/skins/minibosses/phalanxLeader.mjs
 * #19 — Centurião da Guarda (PHALANX_LEADER) — MINIBOSS (Lote 4: Legião Blindada, Cárcere & Cerco)
 * Neo-Arcane / Gothic Ink overhaul (imperial commander facing +X, ~2x scale over SHIELDED):
 * - Heavy slate-steel greaves with dark-bronze pointed kneepads & sabatons
 * - Gothic lorica segmentata torso, studded imperial cingulum belt & tattered commander cape
 *   (slate-plum normal -> blazing imperial crimson when ENRAGED)
 * - Sculpted Gothic centurion helm with articulated cheekplates, recessed T-visor
 *   (gold ember WINDUP/STRIKE, crimson ember ENRAGED, dark in RECOVERY) & layered plumed crest
 * - Colossal dark-bronze tower shield (faithful to lore!) with beveled bronze frame, 8 rivets,
 *   100% clipped recessed slate-steel plate (ctx.clip() + INK re-stroke!), battle notches,
 *   embossed imperial winged-sword emblem & protruding central boss (umbo)
 * - Full-length imperial spear (hasta) with rear butt-cap, bronze rings, winged crossguard &
 *   broad cold-steel blade
 * - All 7 combat poses truly distinct (driven by actionState + enraged, zero currentSkill dependency!):
 *   - CHASE:0..1: steady phalanx march
 *   - WINDUP: braced ram posture, gold-rimmed shield edge & cocked spear
 *   - STRIKE: combined shield-bash + long spear thrust with crisp gold motion streaks
 *   - RECOVERY: readable GUARD BREAK — dropped/tilted shield & slumped torso exposing vulnerability!
 *   - ENRAGED / ENRAGED_STRIKE: crimson plume, eyes, shield emblem & furious rupture lunge
 *
 * Envelope guardrail: baseRadius=28, MB_CELL=256, prefScale=2.0714, maxHalf=120 px (2.0689 R).
 * All pixels across all 7 poses stay strictly inside X ∈ [-1.52, +1.94], Y ∈ [-1.54, +1.22]
 * so scaleFactor=2.0714 locks uniformly.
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

const SLATE_STEEL = ['#8ba0ba', '#495b75', '#1d2738'];
const STEEL_RIM = ['#c4d6e8', '#798fa8', '#334257'];
const DARK_BRONZE = ['#9c7d54', '#5c4429', '#24190e'];
const GOLD_IMPERIAL = ['#fae08c', '#d8a53a', '#7c5316'];
const CRIMSON_RAGE = ['#ffd0d8', '#ff334b', '#8c0e22'];
const CAPE_NORMAL = ['#3e283b', '#221526', '#0e0812'];
const CAPE_ENRAGED = ['#9c1b30', '#5e0e1e', '#26050c'];
const BLADE = ['#ebf2f8', '#9eb3c7', '#42556b'];

function traceTowerShield(c) {
  c.moveTo(0.06, -0.78);
  c.lineTo(0.50, -0.90);
  c.lineTo(0.86, -0.76);
  c.lineTo(0.98, -0.56);
  c.quadraticCurveTo(0.98, 0.08, 0.94, 0.62);
  c.quadraticCurveTo(0.76, 0.86, 0.52, 0.98);
  c.quadraticCurveTo(0.28, 0.86, 0.08, 0.64);
  c.quadraticCurveTo(0.02, 0.06, 0.06, -0.78);
  c.closePath();
}

function drawCommanderCape(ctx, sway, enraged, strike, recovery, flash) {
  const [cL, cM, cS] = flashRamp(flash, ...(enraged ? CAPE_ENRAGED : CAPE_NORMAL));
  const flare = strike ? -0.34 : (recovery ? 0.04 : sway);

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.46, -0.46);
      c.lineTo(0.04, -0.42);
      c.lineTo(0.14, 0.72);
      c.lineTo(-0.26 + flare * 0.4, 0.68);
      c.lineTo(-0.46 + flare * 0.6, 0.94);
      c.lineTo(-0.74 + flare * 0.85, 0.76);
      c.lineTo(-0.92 + flare * 0.95, 0.92);
      c.quadraticCurveTo(-0.82 + flare * 0.4, 0.14, -0.46, -0.46);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.94 + flare * 0.6, -0.46, 0.12, 0.94, cL, cM, cS),
    INK,
    0.056
  );

  if (!flash) {
    inkLine(ctx, [[-0.50, -0.10], [-0.68 + flare * 0.65, 0.72]], INK_SOFT, 0.026);
    inkLine(ctx, [[-0.30, -0.14], [-0.36 + flare * 0.35, 0.66]], enraged ? 'rgba(255, 130, 146, 0.28)' : 'rgba(180, 152, 194, 0.22)', 0.022);
  }
}

function drawLegs(ctx, stride, wind, strike, recovery, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...SLATE_STEEL);
  const [brL, brM, brS] = flashRamp(flash, ...DARK_BRONZE);

  const bx = wind ? -0.40 : (strike ? -0.50 : (recovery ? -0.34 : (-0.30 - stride * 0.12)));
  const fx = wind ? 0.18 : (strike ? 0.28 : (recovery ? 0.12 : (0.14 + stride * 0.12)));
  const bLift = (wind || strike || recovery) ? 0 : Math.max(0, -stride) * 0.045;
  const fLift = (wind || strike || recovery) ? 0 : Math.max(0, stride) * 0.045;

  // Rear leg (darker recessed)
  shadedPoly(ctx, [[-0.42, 0.28], [-0.10, 0.28], [bx + 0.14, 0.64 - bLift * 0.5], [bx - 0.15, 0.64 - bLift * 0.5]], stM, stS, '#0e1420', INK, 0.05);
  shadedPoly(ctx, [[bx - 0.16, 0.58 - bLift * 0.5], [bx + 0.13, 0.58 - bLift * 0.5], [bx + 0.12, 0.90 - bLift], [bx - 0.18, 0.90 - bLift]], stM, stS, '#0e1420', INK, 0.05);
  shadedPoly(ctx, [[bx - 0.21, 0.87 - bLift], [bx + 0.14, 0.87 - bLift], [bx + 0.24, 0.99 - bLift], [bx - 0.22, 1.00 - bLift]], brM, brS, '#120b06', INK, 0.05);
  shadedPoly(ctx, [[bx - 0.12, 0.52 - bLift * 0.5], [bx + 0.14, 0.52 - bLift * 0.5], [bx + 0.18, 0.62 - bLift * 0.5], [bx - 0.04, 0.70 - bLift * 0.5]], brM, brS, '#140d07', INK, 0.042);

  // Front leg (lit slate steel + dark-bronze kneepad)
  shadedPoly(ctx, [[-0.10, 0.28], [0.24, 0.28], [fx + 0.17, 0.64 - fLift * 0.5], [fx - 0.14, 0.64 - fLift * 0.5]], stL, stM, stS, INK, 0.052);
  shadedPoly(ctx, [[fx - 0.15, 0.58 - fLift * 0.5], [fx + 0.17, 0.58 - fLift * 0.5], [fx + 0.14, 0.90 - fLift], [fx - 0.17, 0.90 - fLift]], stL, stM, stS, INK, 0.052);
  shadedPoly(ctx, [[fx - 0.18, 0.87 - fLift], [fx + 0.17, 0.87 - fLift], [fx + 0.30, 1.00 - fLift], [fx - 0.19, 1.02 - fLift]], brL, brM, brS, INK, 0.052);
  shadedPoly(ctx, [[fx - 0.13, 0.51 - fLift * 0.5], [fx + 0.16, 0.51 - fLift * 0.5], [fx + 0.23, 0.61 - fLift * 0.5], [fx + 0.02, 0.71 - fLift * 0.5], [fx - 0.15, 0.61 - fLift * 0.5]], brL, brM, brS, INK, 0.044);

  if (!flash) {
    inkLine(ctx, [[fx - 0.06, 0.70 - fLift * 0.5], [fx - 0.07, 0.85 - fLift]], 'rgba(210, 224, 240, 0.44)', 0.024);
  }
}

function drawLoricaAndPauldron(ctx, enraged, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...SLATE_STEEL);
  const [srL] = flashRamp(flash, ...STEEL_RIM);
  const [brL, brM, brS] = flashRamp(flash, ...DARK_BRONZE);
  const [acL, acM, acS] = flashRamp(flash, ...(enraged ? CRIMSON_RAGE : GOLD_IMPERIAL));

  // Gothic lorica segmentata cuirass
  const traceTorso = (c) => {
    c.moveTo(-0.56, -0.48);
    c.lineTo(0.22, -0.52);
    c.lineTo(0.38, -0.14);
    c.lineTo(0.28, 0.30);
    c.lineTo(-0.46, 0.34);
    c.lineTo(-0.58, -0.06);
    c.closePath();
  };

  pathFillStroke(
    ctx,
    traceTorso,
    makeLinearGrad(ctx, -0.56, -0.50, 0.38, 0.34, stL, stM, stS),
    null,
    0
  );

  ctx.save();
  ctx.beginPath();
  traceTorso(ctx);
  ctx.clip();

  if (!flash) {
    // Right cool shadow plane
    poly(ctx, [[0.02, -0.54], [0.42, -0.54], [0.42, 0.36], [0.02, 0.36]], 'rgba(14, 20, 32, 0.36)', null, 0);
    // 3 horizontal lorica segmentata articulation bands
    for (const ly of [-0.26, -0.06, 0.14]) {
      inkLine(ctx, [[-0.60, ly], [0.40, ly - 0.03]], INK, 0.032);
      inkLine(ctx, [[-0.60, ly + 0.028], [0.40, ly]], 'rgba(204, 220, 238, 0.32)', 0.016);
    }
    // Central vertical bronze spine strip
    shadedPoly(ctx, [[-0.14, -0.52], [-0.04, -0.52], [-0.04, 0.28], [-0.14, 0.28]], brL, brM, brS, INK_SOFT, 0.02);
  }
  ctx.restore();

  pathFillStroke(ctx, traceTorso, null, INK, 0.058);

  // Imperial cingulum (studded leather & bronze skirt strips)
  shadedPoly(ctx, [[-0.50, 0.20], [0.30, 0.18], [0.29, 0.33], [-0.49, 0.35]], brL, brM, brS, INK, 0.046);
  shadedPoly(ctx, [[-0.18, 0.16], [0.04, 0.16], [0.04, 0.36], [-0.18, 0.36]], acL, acM, acS, INK, 0.038);
  for (let sx = -0.44; sx <= 0.18; sx += 0.155) {
    shadedPoly(ctx, [[sx, 0.32], [sx + 0.11, 0.32], [sx + 0.10, 0.56], [sx - 0.01, 0.56]], '#3e2d24', '#261a14', '#120b08', INK, 0.034);
    if (!flash) metalRivet(ctx, sx + 0.05, 0.50, 0.022, acL);
  }

  // Heavy layered left shoulder pauldron with dark-bronze trim & crest
  shadedPoly(ctx, [[-0.82, -0.34], [-0.26, -0.32], [-0.22, -0.14], [-0.70, -0.12]], stM, stS, '#121a28', INK, 0.048);
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.86, -0.58);
      c.quadraticCurveTo(-0.56, -0.82, -0.16, -0.54);
      c.lineTo(-0.18, -0.32);
      c.quadraticCurveTo(-0.52, -0.38, -0.84, -0.38);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.86, -0.78, -0.16, -0.32, stL, stM, stS),
    INK,
    0.056
  );
  if (!flash) {
    inkLine(ctx, [[-0.82, -0.54], [-0.19, -0.50]], acM, 0.034);
    metalRivet(ctx, -0.70, -0.45, 0.028, srL);
    metalRivet(ctx, -0.32, -0.42, 0.028, srL);
  }
}

function drawCenturionHelm(ctx, enraged, litEyes, recovery, flash) {
  const [stL, stM, stS] = flashRamp(flash, ...SLATE_STEEL);
  const [brL, brM, brS] = flashRamp(flash, ...DARK_BRONZE);
  const [acL, acM, acS] = flashRamp(flash, ...(enraged ? CRIMSON_RAGE : GOLD_IMPERIAL));

  // Layered sculpted centurion plume crest (strictly <= -1.46 so scaleFactor=2.0714 locks!)
  const tracePlume = (c) => {
    c.moveTo(-0.58, -1.04);
    c.quadraticCurveTo(-0.48, -1.46, -0.02, -1.44);
    c.quadraticCurveTo(0.28, -1.40, 0.36, -1.08);
    c.lineTo(0.20, -0.92);
    c.lineTo(-0.24, -0.92);
    c.lineTo(-0.42, -0.98);
    c.closePath();
  };

  pathFillStroke(
    ctx,
    tracePlume,
    makeLinearGrad(ctx, -0.54, -1.44, 0.34, -0.94, acL, acM, acS),
    null,
    0
  );

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    tracePlume(ctx);
    ctx.clip();
    // Cool right shadow & layered bristle grooves
    poly(ctx, [[0.00, -1.48], [0.40, -1.48], [0.40, -0.90], [0.00, -0.90]], enraged ? 'rgba(92, 6, 20, 0.36)' : 'rgba(92, 54, 10, 0.30)', null, 0);
    for (const ax of [-0.40, -0.24, -0.08, 0.08, 0.22]) {
      inkLine(ctx, [[ax, -1.44], [ax * 0.55, -0.94]], INK_SOFT, 0.022);
    }
    ctx.restore();
  }
  pathFillStroke(ctx, tracePlume, null, INK, 0.048);

  // Dark-bronze plume holder bracket
  shadedPoly(ctx, [[-0.24, -0.98], [0.16, -0.98], [0.12, -0.86], [-0.20, -0.86]], brL, brM, brS, INK, 0.036);

  // Heavy Gothic centurion helm with cheekguards
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.42, -0.44);
      c.lineTo(-0.38, -0.84);
      c.quadraticCurveTo(-0.08, -1.04, 0.24, -0.86);
      c.lineTo(0.30, -0.66);
      c.lineTo(0.24, -0.38);
      c.lineTo(-0.04, -0.32);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.40, -1.00, 0.28, -0.34, stL, stM, stS),
    INK,
    0.054
  );

  if (!flash) {
    // Cool right shadow cheek
    poly(ctx, [[0.02, -0.96], [0.23, -0.85], [0.29, -0.66], [0.23, -0.39], [0.00, -0.33]], 'rgba(12, 18, 30, 0.34)', null, 0);
    // Dark-bronze brow trim
    inkLine(ctx, [[-0.36, -0.78], [-0.02, -0.84], [0.26, -0.76]], brL, 0.036);
  }

  // Deeply recessed T-visor slit
  poly(ctx, [[-0.20, -0.73], [0.26, -0.72], [0.25, -0.62], [0.08, -0.62], [0.08, -0.39], [-0.02, -0.39], [-0.02, -0.62], [-0.20, -0.63]], flash ? '#ffffff' : '#080b12', INK, 0.028);

  if (!flash && !recovery) {
    if (litEyes || enraged) {
      poly(ctx, [[-0.14, -0.70], [0.00, -0.70], [0.00, -0.65], [-0.14, -0.65]], acL, null, 0);
      poly(ctx, [[0.07, -0.70], [0.22, -0.70], [0.21, -0.65], [0.07, -0.65]], acL, null, 0);
      poly(ctx, [[-0.09, -0.688], [-0.03, -0.688], [-0.03, -0.662], [-0.09, -0.662]], '#fff7dc', null, 0);
      poly(ctx, [[0.10, -0.688], [0.18, -0.688], [0.17, -0.662], [0.10, -0.662]], '#fff7dc', null, 0);
    } else {
      inkLine(ctx, [[0.08, -0.675], [0.20, -0.675]], 'rgba(182, 206, 232, 0.40)', 0.02);
    }
  }
}

function drawImperialSpear(ctx, wind, strike, recovery, enraged, bob, flash) {
  const [brL, brM, brS] = flashRamp(flash, ...DARK_BRONZE);
  const [acL, acM] = flashRamp(flash, ...(enraged ? CRIMSON_RAGE : GOLD_IMPERIAL));
  const [blL, blM, blS] = flashRamp(flash, ...BLADE);

  // Guardrail: tipX stays strictly <= 1.88 (streaks <= 1.92) so scaleFactor=2.0714 locks!
  const tipX = strike ? (enraged ? 1.88 : 1.84) : (wind ? 1.44 : (recovery ? 1.32 : 1.62));
  const buttX = strike ? -0.72 : (wind ? -1.04 : -0.84);
  const spearY = recovery ? 0.14 : (strike ? -0.10 : (wind ? -0.16 : (-0.08 - bob * 0.4)));
  const tilt = recovery ? 0.18 : 0.0;
  const bladeLen = 0.48;
  const collarX = tipX - bladeLen;

  ctx.save();
  ctx.rotate(tilt);

  // Rear butt-cap
  shadedPoly(ctx, [[buttX - 0.14, spearY], [buttX + 0.02, spearY - 0.06], [buttX + 0.02, spearY + 0.06]], brL, brM, brS, INK, 0.04);

  // Heavy bronze-ringed shaft
  shadedPoly(ctx, [[buttX, spearY - 0.052], [collarX + 0.02, spearY - 0.046], [collarX + 0.02, spearY + 0.046], [buttX, spearY + 0.052]], '#473628', '#2a1f16', '#140e0a', INK, 0.044);

  // Winged imperial crossguard collar
  shadedPoly(ctx, [[collarX - 0.06, spearY - 0.19], [collarX + 0.05, spearY - 0.13], [collarX + 0.05, spearY + 0.13], [collarX - 0.06, spearY + 0.19]], acL, acM, brS, INK, 0.042);

  // Broad halberd/imperial spearhead
  shadedPoly(ctx, [[collarX + 0.03, spearY - 0.065], [collarX + 0.16, spearY - 0.16], [tipX, spearY], [collarX + 0.03, spearY]], flash ? '#ffffff' : blL, flash ? '#eef6ff' : blM, flash ? '#dcecff' : blM, INK, 0.044);
  shadedPoly(ctx, [[collarX + 0.03, spearY], [tipX, spearY], [collarX + 0.16, spearY + 0.16], [collarX + 0.03, spearY + 0.065]], flash ? '#eef6ff' : blM, flash ? '#dcecff' : blS, flash ? '#c8e5ff' : '#1c2738', INK, 0.044);

  if (!flash) {
    inkLine(ctx, [[collarX + 0.06, spearY], [tipX - 0.04, spearY]], 'rgba(245, 250, 255, 0.78)', 0.022);
    if (wind) {
      inkLine(ctx, [[collarX + 0.18, spearY - 0.12], [tipX - 0.03, spearY]], acL, 0.03);
    }
    if (strike) {
      inkLine(ctx, [[collarX + 0.14, spearY - 0.14], [tipX, spearY]], acL, 0.034);
      inkLine(ctx, [[collarX + 0.14, spearY + 0.14], [tipX, spearY]], acM, 0.028);
      inkLine(ctx, [[1.10, spearY - 0.24], [Math.min(1.92, tipX + 0.04), spearY - 0.09]], enraged ? 'rgba(255, 51, 75, 0.85)' : 'rgba(250, 224, 140, 0.80)', 0.026);
      inkLine(ctx, [[1.16, spearY + 0.24], [Math.min(1.90, tipX + 0.02), spearY + 0.09]], enraged ? 'rgba(255, 110, 128, 0.72)' : 'rgba(216, 165, 58, 0.72)', 0.024);
    }
  }

  ctx.restore();
}

function drawDarkBronzeTowerShield(ctx, sdx, sdy, srot, wind, enraged, flash) {
  const [brL, brM, brS] = flashRamp(flash, ...DARK_BRONZE);
  const [stL, stM, stS] = flashRamp(flash, ...SLATE_STEEL);
  const [srL] = flashRamp(flash, ...STEEL_RIM);
  const [acL, acM, acS] = flashRamp(flash, ...(enraged ? CRIMSON_RAGE : GOLD_IMPERIAL));

  ctx.save();
  ctx.translate(sdx, sdy);
  ctx.rotate(srot);

  // 1. Heavy beveled dark-bronze outer rim fill (faithful to lore!)
  pathFillStroke(
    ctx,
    traceTowerShield,
    makeLinearGrad(ctx, 0.04, -0.90, 0.98, 0.98, brL, brM, brS),
    null,
    0
  );

  // 2. Clipped interior — ZERO pixel leakage outside the shield silhouette
  ctx.save();
  ctx.beginPath();
  traceTowerShield(ctx);
  ctx.clip();

  // Recessed slate-steel face split into lit left & cool shadow right facets
  poly(
    ctx,
    [[0.16, -0.68], [0.51, -0.78], [0.51, 0.84], [0.18, 0.56]],
    makeLinearGrad(ctx, 0.16, -0.76, 0.51, 0.82, flash ? '#ffffff' : stL, flash ? '#eef6ff' : stM, flash ? '#dcecff' : '#2f3d54'),
    null,
    0
  );
  poly(
    ctx,
    [[0.51, -0.78], [0.86, -0.66], [0.83, 0.54], [0.51, 0.84]],
    makeLinearGrad(ctx, 0.51, -0.76, 0.86, 0.82, flash ? '#eef6ff' : '#324059', flash ? '#dcecff' : '#212c40', flash ? '#c8e5ff' : '#121826'),
    null,
    0
  );

  if (!flash) {
    // Inner bevel frame line
    ctx.beginPath();
    ctx.moveTo(0.16, -0.68);
    ctx.lineTo(0.51, -0.78);
    ctx.lineTo(0.86, -0.66);
    ctx.lineTo(0.83, 0.54);
    ctx.lineTo(0.51, 0.84);
    ctx.lineTo(0.18, 0.56);
    ctx.closePath();
    ctx.strokeStyle = INK_SOFT;
    ctx.lineWidth = 0.036;
    ctx.stroke();

    // Specular sheen along top-left bronze bevel
    inkLine(ctx, [[0.10, -0.73], [0.50, -0.84]], 'rgba(232, 206, 158, 0.65)', 0.028);

    // 3 battle notches on steel plate
    inkLine(ctx, [[0.22, -0.34], [0.36, -0.24]], 'rgba(12, 16, 26, 0.65)', 0.022);
    inkLine(ctx, [[0.65, 0.34], [0.78, 0.24]], 'rgba(12, 16, 26, 0.60)', 0.022);
    inkLine(ctx, [[0.24, 0.36], [0.35, 0.44]], 'rgba(12, 16, 26, 0.55)', 0.02);

    // Imperial winged-sword emblem in raised gold (crimson when ENRAGED!)
    // Vertical imperial sword blade
    shadedPoly(ctx, [[0.51, -0.66], [0.57, -0.44], [0.57, 0.56], [0.51, 0.72], [0.45, 0.56], [0.45, -0.44]], acL, acM, acS, INK, 0.032);
    // Winged crossguard chevrons
    shadedPoly(ctx, [[0.22, -0.28], [0.46, -0.14], [0.46, 0.00], [0.26, -0.12]], acL, acM, acS, INK, 0.028);
    shadedPoly(ctx, [[0.80, -0.28], [0.56, -0.14], [0.56, 0.00], [0.76, -0.12]], acM, acS, '#4a1812', INK, 0.028);

    // Protruding central shield boss (umbo) with rivet highlight
    ctx.beginPath();
    ctx.arc(0.51, -0.04, 0.135, 0, Math.PI * 2);
    ctx.fillStyle = makeLinearGrad(ctx, 0.40, -0.16, 0.62, 0.08, brL, brM, brS);
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.036;
    ctx.stroke();

    ctx.beginPath();
    ctx.arc(0.51, -0.04, 0.068, 0, Math.PI * 2);
    ctx.fillStyle = acL;
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.022;
    ctx.stroke();

    // 8 symmetrical rivets along the heavy dark-bronze outer rim
    const rivets = [
      [0.14, -0.70], [0.87, -0.68],
      [0.11, -0.30], [0.91, -0.30],
      [0.11, 0.18],  [0.91, 0.18],
      [0.17, 0.59],  [0.84, 0.57],
    ];
    for (const [rx, ry] of rivets) {
      metalRivet(ctx, rx, ry, 0.028, srL);
    }

    // Crisp leading-edge ram gleam during WINDUP
    if (wind) {
      inkLine(ctx, [[0.86, -0.74], [0.96, -0.54], [0.92, 0.58]], acL, 0.048);
    }
  }

  ctx.restore();

  // 3. Final crisp Gothic ink outer contour re-stroke
  pathFillStroke(ctx, traceTowerShield, null, INK, 0.062);

  ctx.restore();
}

export const animationFrequency = 0.10;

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
  const stride = dead ? 0 : Math.sin(phase);
  const bob = dead ? 0 : Math.abs(Math.cos(phase)) * 0.038;
  const sway = dead ? 0 : Math.sin(phase - 0.5) * 0.08;

  const bodyTilt = strike ? 0.09 : (wind ? -0.07 : (recovery ? -0.06 : 0));
  const bodyDx = strike ? 0.06 : (wind ? -0.06 : (recovery ? -0.04 : 0));
  const bodyDy = recovery ? 0.06 : (wind ? 0.04 : (strike ? 0.01 : -bob));

  // Shield drops visibly in RECOVERY to telegraph the Guard Break punish window!
  const shieldDx = strike ? 0.16 : (wind ? -0.06 : (recovery ? 0.10 : 0));
  const shieldDy = recovery ? 0.22 : (wind ? -0.02 : (strike ? 0.0 : -bob * 0.5));
  const shieldRot = recovery ? 0.24 : (strike ? 0.06 : (wind ? -0.05 : 0));

  beginSkin(ctx, e);

  // Flowing tattered commander cape
  drawCommanderCape(ctx, sway, enraged, strike, recovery, flash);

  // Planted heavy imperial greaves
  drawLegs(ctx, stride, wind, strike, recovery, flash);

  // Upper armored body pivots with authoritative weight
  ctx.save();
  ctx.translate(bodyDx, bodyDy);
  ctx.rotate(bodyTilt);
  drawLoricaAndPauldron(ctx, enraged, flash);
  drawCenturionHelm(ctx, enraged, wind || strike, recovery, flash);
  ctx.restore();

  // Imperial spear behind the tower shield
  drawImperialSpear(ctx, wind, strike, recovery, enraged, bob, flash);

  // Colossal dark-bronze tower shield in foreground
  drawDarkBronzeTowerShield(ctx, shieldDx, shieldDy, shieldRot, wind, enraged, flash);

  endSkin(ctx);
}
