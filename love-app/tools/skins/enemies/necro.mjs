/**
 * love-app/tools/skins/enemies/necro.mjs
 * #29 — Cultista das Sombras (NECRO) — Lote 7: Culto Sombrio & Runas Arcanas (1/6)
 * Neo-Arcane / Gothic Ink overhaul ("Arquivista do Vácuo Profano"):
 * - Fallen noble cultist in tattered deep-plum ceremonial robes (100% clipped ctx.clip() + INK re-stroke!)
 *   with billowing ragged hem, aged-gold runic vertical stole & bronze reliquary throat clasp
 * - Sculpted pointed gothic hood with deep shadow void & contained spectral-cyan eye slits
 * - Flowing left sleeve ending in an articulated skeletal hand (real bony phalanges + thumb — no white mitten!)
 *   raising a crisp spectral-cyan diamond summoning sigil when summonTimer > 125
 * - Gnarled dark-wood/iron relic staff crowned with an anatomically sculpted horned skull + bronze crown
 *   and charging violet/white shadow bolt orb replicated 1:1 in love-app/src/render/hordeRenderer.lua:766!
 * - Fixes legacy WINDUP bug (driven by combatState === 'WINDUP' as well as shadowBoltTimer > 85)
 * - Uses existing BODY:0..5 split (0 extra atlas slots!)
 *
 * Envelope guardrail: baseRadius=15, MOB_CELL=160, prefScale=2.5333, maxHalf=72 px (1.8947 R).
 * All pixels across all 13 frames (CHASE:0..5, WINDUP:0, BODY:0..5) stay strictly inside
 * X ∈ [-1.42, +1.68], Y ∈ [-1.56, +1.34] so scaleFactor=2.5333 locks uniformly.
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
  makeLinearGrad,
  flashRamp,
} from '../skinStyle.mjs';

export const animationFrequency = 0.14;

const ROBE_PLUM = ['#8241b0', '#481d6e', '#1a092b'];
const ROBE_INNER = ['#2c1145', '#150724', '#08030f'];
const GOLD_TRIM = ['#e6c273', '#9e762d', '#473210'];
const STAFF_WOOD = ['#5e453b', '#33231e', '#140d0b'];
const BONE = [BONE_LIGHT, BONE_MID, BONE_DARK];
const SPECTRAL_CYAN = ['#d8fff9', '#38e8cf', '#0f8c82'];
const VOID_ORB = ['#f2d6ff', '#b55cff', '#5c1499'];

function drawRobeBody(ctx, e, fc, flash) {
  const dead = e.deathPose !== undefined;
  const casting = !dead && (((e.shadowBoltTimer || 0) > 85) || e.combatState === 'WINDUP');
  const summoning = !dead && (e.summonTimer || 0) > 125;

  const phase = fc * animationFrequency;
  const hover = dead ? 0 : Math.sin(phase) * 0.10;
  const billow = dead ? 0 : Math.cos(phase) * 0.11;

  const [rpL, rpM, rpS] = flashRamp(flash, ...ROBE_PLUM);
  const [riL, riM, riS] = flashRamp(flash, ...ROBE_INNER);
  const [gdL, gdM, gdS] = flashRamp(flash, ...GOLD_TRIM);
  const [cyL, cyM] = flashRamp(flash, ...SPECTRAL_CYAN);

  ctx.save();
  ctx.translate(0, hover);

  // 1. Billowing tattered ceremonial robe (100% clipped!)
  const traceRobe = (c) => {
    c.moveTo(-0.44, -0.52);
    c.lineTo(0.32, -0.52);
    c.lineTo(0.58, 0.24);
    c.lineTo(0.64 + billow * 0.45, 0.96);
    c.lineTo(0.34 + billow * 0.25, 0.78);
    c.lineTo(0.14 - billow * 0.2, 1.12);
    c.lineTo(-0.10 + billow * 0.25, 0.84);
    c.lineTo(-0.32 - billow * 0.3, 1.08);
    c.lineTo(-0.46 - billow * 0.15, 0.78);
    c.lineTo(-0.68 + billow * 0.4, 0.98);
    c.lineTo(-0.56, 0.18);
    c.closePath();
  };
  pathFillStroke(ctx, traceRobe, makeLinearGrad(ctx, -0.68, -0.52, 0.64, 1.12, rpL, rpM, rpS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceRobe(ctx);
    ctx.clip();

    // Deep dark inner void under robe pleats
    poly(ctx, [[-0.36, 0.36], [0.36, 0.36], [0.68, 1.18], [-0.72, 1.18]], riS, null, 0);
    // Cool right shadow drapery
    poly(ctx, [[0.14, -0.56], [0.72, -0.56], [0.72, 1.18], [0.06, 1.18]], 'rgba(14, 5, 24, 0.48)', null, 0);
    // Vertical sunlit cloth fold creases
    inkLine(ctx, [[-0.36, -0.22], [-0.52, 0.86]], 'rgba(182, 132, 224, 0.30)', 0.042);
    inkLine(ctx, [[-0.22, -0.18], [-0.28, 0.88]], INK_SOFT, 0.032);
    inkLine(ctx, [[0.22, -0.22], [0.36, 0.86]], INK_SOFT, 0.032);

    // Ceremonial aged-gold vertical stole with tiny inked runic chevrons
    shadedPoly(ctx, [[-0.14, -0.44], [0.10, -0.44], [0.14 + billow * 0.1, 0.88], [-0.16 + billow * 0.1, 0.88]], gdL, gdM, gdS, INK, 0.03);
    inkLine(ctx, [[-0.08, 0.02], [-0.02, 0.12], [0.04, 0.02]], '#2c1145', 0.024);
    inkLine(ctx, [[-0.08, 0.28], [-0.02, 0.38], [0.04, 0.28]], '#2c1145', 0.024);
    inkLine(ctx, [[-0.08, 0.54], [-0.02, 0.64], [0.04, 0.54]], '#2c1145', 0.024);

    // Subtle tattered gold trim along lower hem
    inkLine(ctx, [[-0.66 + billow * 0.4, 0.92], [-0.46 - billow * 0.15, 0.72], [-0.32 - billow * 0.3, 1.00]], gdM, 0.028);
    inkLine(ctx, [[0.14 - billow * 0.2, 1.02], [0.34 + billow * 0.25, 0.72], [0.62 + billow * 0.45, 0.90]], gdM, 0.028);

    ctx.restore();
  }
  pathFillStroke(ctx, traceRobe, null, INK, 0.056);

  // 2. Layered noble shoulder mantle-collar & bronze reliquary brooch
  const traceMantle = (c) => {
    c.moveTo(-0.74, -0.58);
    c.lineTo(-0.34, -0.44);
    c.lineTo(0.26, -0.46);
    c.lineTo(0.56, -0.68);
    c.lineTo(0.46, -0.14);
    c.lineTo(-0.04, 0.02);
    c.lineTo(-0.46, -0.14);
    c.closePath();
  };
  shadedPoly(
    ctx,
    [[-0.74, -0.58], [-0.34, -0.44], [0.26, -0.46], [0.56, -0.68], [0.46, -0.14], [-0.04, 0.02], [-0.46, -0.14]],
    rpL, rpM, riM, INK, 0.052
  );
  if (!flash) {
    inkLine(ctx, [[-0.44, -0.16], [-0.04, -0.02], [0.44, -0.16]], gdL, 0.036);
    // Faceted gold + spectral-cyan throat brooch clasp
    shadedPoly(ctx, [[-0.04, -0.46], [0.09, -0.34], [-0.04, -0.22], [-0.17, -0.34]], gdL, gdM, gdS, INK, 0.03);
    ctx.beginPath();
    ctx.arc(-0.04, -0.34, 0.046, 0, Math.PI * 2);
    ctx.fillStyle = (casting || summoning) ? cyL : cyM;
    ctx.fill();
  }

  // 3. Sculpted pointed gothic hood with deep shadow void & cyan eye slits
  const traceHood = (c) => {
    c.moveTo(-0.44, -0.58);
    c.lineTo(-0.32, -1.16);
    c.quadraticCurveTo(0.02, -1.52, 0.22, -1.38);
    c.quadraticCurveTo(0.44, -1.04, 0.42, -0.52);
    c.lineTo(0.28, -0.34);
    c.lineTo(-0.32, -0.34);
    c.closePath();
  };
  pathFillStroke(ctx, traceHood, makeLinearGrad(ctx, -0.44, -1.46, 0.42, -0.34, rpL, rpM, rpS), INK, 0.056);

  if (!flash) {
    // Top-left hood fold highlight
    inkLine(ctx, [[-0.26, -1.08], [-0.02, -1.34], [0.16, -1.26]], 'rgba(196, 152, 235, 0.38)', 0.036);
    // Gold hood rim trim
    inkLine(ctx, [[-0.36, -0.52], [-0.14, -1.12], [0.22, -0.82], [0.34, -0.44]], gdM, 0.026);
    // Deep cavernous face void
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.24, -0.54);
        c.quadraticCurveTo(0.04, -1.18, 0.28, -0.54);
        c.lineTo(0.18, -0.36);
        c.lineTo(-0.18, -0.36);
        c.closePath();
      },
      '#09050f', null, 0
    );
    // Crisp slanted spectral-cyan eye slits + tiny hot cores
    const eyeCol = (casting || summoning) ? cyL : cyM;
    const eyeW = (casting || summoning) ? 0.08 : 0.064;
    inkLine(ctx, [[-0.14, -0.66], [-0.01, -0.60]], eyeCol, eyeW);
    inkLine(ctx, [[0.07, -0.60], [0.20, -0.66]], eyeCol, eyeW);
    ctx.beginPath();
    ctx.arc(-0.06, -0.63, 0.022, 0, Math.PI * 2);
    ctx.arc(0.12, -0.63, 0.022, 0, Math.PI * 2);
    ctx.fillStyle = '#ffffff';
    ctx.fill();
  }

  ctx.restore();
}

function drawCastingParts(ctx, e, fc, flash) {
  const dead = e.deathPose !== undefined;
  const casting = !dead && (((e.shadowBoltTimer || 0) > 85) || e.combatState === 'WINDUP');
  const summoning = !dead && (e.summonTimer || 0) > 125;

  const phase = fc * animationFrequency;
  const hover = dead ? 0 : Math.sin(phase) * 0.10;
  const billow = dead ? 0 : Math.cos(phase) * 0.11;
  const aim = 0; // Local baked angle = 0 (+X); hordeRenderer rotates live 360°

  const [rpL, rpM, rpS] = flashRamp(flash, ...ROBE_PLUM);
  const [gdL, gdM, gdS] = flashRamp(flash, ...GOLD_TRIM);
  const [wdL, wdM, wdS] = flashRamp(flash, ...STAFF_WOOD);
  const [bnL, bnM, bnD] = flashRamp(flash, ...BONE);
  const [cyL, cyM, cyS] = flashRamp(flash, ...SPECTRAL_CYAN);
  const [voL, voM, voS] = flashRamp(flash, ...VOID_ORB);

  // 1. Left draped sleeve & articulated skeletal hand (real phalanges — no mitten!)
  const handY = summoning ? -0.62 : (casting ? -0.12 : 0.16 + billow * 0.4);
  ctx.save();
  ctx.translate(0, hover);

  inkLine(ctx, [[-0.34, -0.24], [-0.64, -0.02], [-0.82, handY]], INK, 0.25);
  inkLine(ctx, [[-0.34, -0.24], [-0.64, -0.02], [-0.82, handY]], rpM, 0.16);
  if (!flash) {
    inkLine(ctx, [[-0.36, -0.26], [-0.64, -0.05], [-0.80, handY - 0.02]], rpL, 0.055);
    // Gold sleeve cuff
    inkLine(ctx, [[-0.78, handY + 0.06], [-0.88, handY - 0.02]], gdL, 0.055);
  }

  // Articulated skeletal hand: carpals + 3 fanned bony fingers + thumb
  shadedPoly(ctx, [[-0.90, handY + 0.08], [-0.94, handY - 0.08], [-0.74, handY - 0.08], [-0.76, handY + 0.08]], bnL, bnM, bnD, INK, 0.036);
  for (const [dx, dy] of [[-0.14, -0.22], [-0.02, -0.26], [0.10, -0.20]]) {
    inkLine(ctx, [[-0.84 + dx * 0.4, handY - 0.06], [-0.84 + dx, handY + dy]], INK, 0.072);
    inkLine(ctx, [[-0.84 + dx * 0.4, handY - 0.06], [-0.84 + dx, handY + dy]], bnL, 0.034);
  }
  inkLine(ctx, [[-0.76, handY - 0.02], [-0.66, handY - 0.10]], INK, 0.065);
  inkLine(ctx, [[-0.76, handY - 0.02], [-0.66, handY - 0.10]], bnM, 0.03);

  // Spectral-cyan summoning sigil & crisp rising flame when summoning
  if (summoning && !flash) {
    const sy = handY - 0.42;
    poly(ctx, [[-0.84, sy - 0.22], [-0.64, sy], [-0.84, sy + 0.22], [-1.04, sy]], cyS, cyL, 0.032);
    poly(ctx, [[-0.84, sy - 0.13], [-0.72, sy], [-0.84, sy + 0.13], [-0.96, sy]], cyM, null, 0);
    poly(ctx, [[-0.84, sy - 0.06], [-0.78, sy], [-0.84, sy + 0.06], [-0.90, sy]], '#ffffff', null, 0);
  }

  ctx.restore();

  // 2. Horned skull relic staff (idle upright OR aimed 360° from pivot (0, -0.32))
  ctx.save();
  if (casting) {
    ctx.translate(0, -0.32);
    ctx.rotate(aim + (dead ? e.deathPose * 0.45 : 0));
  } else {
    ctx.translate(0.74, -0.78 + hover);
    ctx.rotate(-Math.PI / 2 + 0.08 + billow * 0.12 + (dead ? e.deathPose * 0.45 : 0));
  }
  const tip = casting ? 1.16 : 0.28;

  // Twisted dark-wood relic shaft + gold mount ferrules
  inkLine(ctx, [[tip - 1.64, 0.02], [tip - 0.96, -0.03], [tip - 0.46, 0.02], [tip - 0.14, 0]], INK, 0.175);
  inkLine(ctx, [[tip - 1.64, 0.02], [tip - 0.96, -0.03], [tip - 0.46, 0.02], [tip - 0.14, 0]], wdM, 0.088);
  if (!flash) {
    inkLine(ctx, [[tip - 1.56, 0.00], [tip - 0.96, -0.05], [tip - 0.22, -0.02]], wdL, 0.028);
    // Gold/iron binding rings near skull mount
    poly(ctx, [[tip - 0.34, -0.09], [tip - 0.26, -0.09], [tip - 0.26, 0.09], [tip - 0.34, 0.09]], gdM, INK, 0.026);
    poly(ctx, [[tip - 0.22, -0.10], [tip - 0.14, -0.10], [tip - 0.14, 0.10], [tip - 0.22, 0.10]], gdL, INK, 0.026);
  }

  // Twin curved aged-gold ritual crown horns behind skull
  for (const s of [-1, 1]) {
    shadedPoly(
      ctx,
      [[tip - 0.10, s * 0.14], [tip - 0.30, s * 0.36], [tip - 0.04, s * 0.30], [tip + 0.04, s * 0.16]],
      gdL, gdM, gdS, INK, 0.032
    );
  }

  // Sculpted relic cranium + zygomatic cheekbones + tapered jaw with tiny teeth
  const traceSkull = (c) => {
    c.moveTo(tip - 0.16, -0.16);
    c.quadraticCurveTo(tip + 0.06, -0.32, tip + 0.24, -0.16);
    c.quadraticCurveTo(tip + 0.30, 0.00, tip + 0.22, 0.16);
    c.lineTo(tip + 0.14, 0.22);
    c.lineTo(tip + 0.12, 0.32);
    c.lineTo(tip - 0.08, 0.32);
    c.lineTo(tip - 0.12, 0.20);
    c.quadraticCurveTo(tip - 0.24, 0.06, tip - 0.16, -0.16);
    c.closePath();
  };
  pathFillStroke(ctx, traceSkull, makeLinearGrad(ctx, tip - 0.22, -0.26, tip + 0.26, 0.32, bnL, bnM, bnD), INK, 0.046);

  if (!flash) {
    // Sunken eye sockets + nasal cavity
    const sockCol = casting ? cyM : '#120d17';
    poly(ctx, [[tip - 0.12, -0.09], [tip + 0.01, -0.04], [tip - 0.05, 0.06], [tip - 0.14, 0.01]], sockCol, INK, 0.018);
    poly(ctx, [[tip + 0.06, -0.04], [tip + 0.19, -0.09], [tip + 0.21, 0.01], [tip + 0.12, 0.06]], sockCol, INK, 0.018);
    poly(ctx, [[tip + 0.02, 0.07], [tip + 0.06, 0.14], [tip - 0.01, 0.14]], '#120d17', null, 0);
    // Tiny carved teeth lines
    inkLine(ctx, [[tip - 0.04, 0.22], [tip - 0.04, 0.30]], INK, 0.02);
    inkLine(ctx, [[tip + 0.02, 0.22], [tip + 0.02, 0.30]], INK, 0.02);
    inkLine(ctx, [[tip + 0.08, 0.22], [tip + 0.08, 0.30]], INK, 0.02);
    if (casting) {
      ctx.beginPath();
      ctx.arc(tip - 0.06, -0.02, 0.026, 0, Math.PI * 2);
      ctx.arc(tip + 0.14, -0.02, 0.026, 0, Math.PI * 2);
      ctx.fillStyle = cyL;
      ctx.fill();
    }
  }

  // Charging violet/white Shadow Bolt orb right in front of horned skull (matches enemyBehaviors spawn 1:1!)
  if (casting && !flash) {
    const charge = Math.max(0, Math.min(1, ((e.shadowBoltTimer || 110) - 85) / 46));
    const ox = tip + 0.28;
    const orbR = 0.14 + charge * 0.08;
    ctx.beginPath();
    ctx.arc(ox, 0, orbR, 0, Math.PI * 2);
    ctx.fillStyle = voM;
    ctx.fill();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.036;
    ctx.stroke();

    ctx.beginPath();
    ctx.arc(ox, 0, orbR * 0.56, 0, Math.PI * 2);
    ctx.fillStyle = voL;
    ctx.fill();

    // Crisp tiny orbiting arcane shard
    poly(ctx, [[ox, -orbR - 0.10], [ox + 0.05, -orbR - 0.03], [ox, -orbR + 0.04], [ox - 0.05, -orbR - 0.03]], cyL, null, 0);
  }

  ctx.restore();
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  beginSkin(ctx, e);
  drawRobeBody(ctx, e, fc, flash);
  drawCastingParts(ctx, e, fc, flash);
  endSkin(ctx);
}

export function drawBody(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  beginSkin(ctx, e);
  drawRobeBody(ctx, e, fc, flash);
  endSkin(ctx);
}

export function drawLive(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  beginSkin(ctx, e);
  drawCastingParts(ctx, e, fc, flash);
  endSkin(ctx);
}

export function drawDying(de, t) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, t * 4);
  ctx.scale(1 - t * 0.15, 1 + t * 0.10);
  draw(de);
  ctx.restore();
}
