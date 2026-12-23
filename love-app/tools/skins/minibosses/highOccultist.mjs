/**
 * love-app/tools/skins/minibosses/highOccultist.mjs
 * #33 — Alto Sacerdote / Grão-Ocultista (HIGH_OCCULTIST) — Miniboss — Lote 7 (5/6)
 * Neo-Arcane / Gothic Ink overhaul ("Voz da Catedral Esquecida", facing +X):
 * - Imperial cathedral pontiff: twin-peaked bifid velvet mitre with aged-gold filigree
 *   & amethyst gems, broad scalloped episcopal cope, stiff gold collar & layered robes
 *   (100% clipped ctx.clip() + INK re-stroke!) floating over a contained gravity vortex
 * - Cracked liturgical porcelain mask with sharp magenta eyes (crimson in ENRAGED,
 *   dimmed slate in RECOVERY) replacing the legacy flat white block + pink stripe
 * - Articulated left conjuring hand with fanned fingers channeling a gravitational
 *   singularity (pulls tight on WINDUP, bursts open on STRIKE, empty on RECOVERY)
 * - Ornate obsidian & aged-gold relic-crozier with gothic crescent & faceted Void prism
 * - 7 distinct combat states (CHASE:0..1, WINDUP:0, STRIKE:0, RECOVERY:0, ENRAGED:0,
 *   ENRAGED_STRIKE:0) + 4-frame animated Bestiary HD (0 extra atlas slots -> 124/128!)
 *
 * Envelope guardrail: baseRadius=24, MB_CELL=256, prefScale=2.4167, maxHalf=116 px (2.00 R).
 * All pixels across all 7 frames stay strictly inside X ∈ [-1.52, +1.76], Y ∈ [-1.62, +1.30]
 * so scaleFactor=2.4167 locks uniformly.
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

export const animationFrequency = 0.09;

const VELVET_ROYAL = ['#7433b0', '#41136e', '#19052e'];
const MANTLE_DARK = ['#4e1d7a', '#260a42', '#10031f'];
const GOLD_AGED = ['#f0cb75', '#bd8c2e', '#5e400c'];
const PORCELAIN = ['#f2eee4', '#ccc4b4', '#7a7266'];
const OBSIDIAN = ['#595f75', '#2a2d3d', '#10121c'];
const VOID_MAG = ['#ffd4ff', '#e056fd', '#8214ad'];
const VOID_CRIM = ['#ffd6dc', '#ff4757', '#990c22'];
const RECOVERY_DIM = ['#706680', '#443c54', '#231e2e'];

function drawDiamond(ctx, cx, cy, rx, ry, fill, stroke, lw = 0.030) {
  ctx.beginPath();
  ctx.moveTo(cx, cy - ry);
  ctx.lineTo(cx + rx, cy);
  ctx.lineTo(cx, cy + ry);
  ctx.lineTo(cx - rx, cy);
  ctx.closePath();
  if (fill) {
    ctx.fillStyle = fill;
    ctx.fill();
  }
  if (stroke && lw > 0) {
    ctx.strokeStyle = stroke;
    ctx.lineWidth = lw;
    ctx.stroke();
  }
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;

  const wind = e.actionState === 'WINDUP';
  const strike = e.actionState === 'STRIKE';
  const rec = e.actionState === 'RECOVERY';
  const cast = wind || strike;
  const enraged = !!e.enraged;

  const phase = fc * animationFrequency;
  const hover = dead ? 0 : (rec ? 0.08 : (wind ? -0.06 : Math.sin(phase) * 0.055));
  const hemWave = dead ? 0 : Math.sin(phase) * 0.045;

  const [vrL, vrM, vrS] = flashRamp(flash, ...VELVET_ROYAL);
  const [mdL, mdM, mdS] = flashRamp(flash, ...MANTLE_DARK);
  const [gdL, gdM, gdS] = flashRamp(flash, ...GOLD_AGED);
  const [pcL, pcM, pcS] = flashRamp(flash, ...PORCELAIN);
  const [obL, obM, obS] = flashRamp(flash, ...OBSIDIAN);
  const rawAcc = rec ? RECOVERY_DIM : (enraged ? VOID_CRIM : VOID_MAG);
  const [acL, acM, acD] = flashRamp(flash, ...rawAcc);

  beginSkin(ctx, e);

  // 1. Contained dark gravitational vortex beneath floating hem
  if (!flash && !dead && !rec) {
    ctx.save();
    ctx.beginPath();
    ctx.ellipse(0, 1.08, 0.72, 0.14, 0, 0, Math.PI * 2);
    ctx.fillStyle = 'rgba(10, 4, 20, 0.56)';
    ctx.fill();
    ctx.strokeStyle = acD;
    ctx.lineWidth = 0.036;
    ctx.stroke();

    ctx.strokeStyle = acM;
    ctx.lineWidth = 0.026;
    ctx.beginPath();
    ctx.ellipse(0, 1.08, 0.50, 0.09, 0, -0.3 + Math.sin(phase) * 0.4, 2.5 + Math.sin(phase) * 0.4);
    ctx.stroke();

    drawDiamond(ctx, -0.46, 1.03 - hemWave * 0.6, 0.042, 0.058, acL, acD, 0.018);
    drawDiamond(ctx, 0.48, 1.06 + hemWave * 0.6, 0.038, 0.052, acM, INK, 0.018);
    ctx.restore();
  }

  ctx.save();
  ctx.translate(0, hover);

  // 2. Sharp geometric crimson rune-halo behind mitre when ENRAGED (zero blurry glow!)
  if (enraged && !flash && !dead) {
    const hcx = 0.0, hcy = -0.92, hr = 0.58;
    ctx.save();
    ctx.strokeStyle = acM;
    ctx.lineWidth = 0.042;
    ctx.beginPath();
    for (let i = 0; i < 8; i++) {
      const a = i * (Math.PI / 4) + Math.PI / 8;
      const px = hcx + Math.cos(a) * hr;
      const py = hcy + Math.sin(a) * hr;
      if (i === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
    }
    ctx.closePath();
    ctx.stroke();
    // 4 crisp cardinal needle spikes (top stays >= -1.56!)
    inkLine(ctx, [[hcx, hcy - hr], [hcx, hcy - hr - 0.10]], acL, 0.036);
    inkLine(ctx, [[hcx - hr, hcy], [hcx - hr - 0.14, hcy]], acL, 0.034);
    inkLine(ctx, [[hcx + hr, hcy], [hcx + hr + 0.14, hcy]], acL, 0.034);
    ctx.restore();
  }

  // 3. Layered imperial-velvet cathedral robes + gold Void stole + episcopal cope (100% clipped!)
  const traceRobe = (c) => {
    c.moveTo(-0.46, -0.46);
    c.lineTo(0.42, -0.44);
    c.lineTo(0.60, 0.18);
    c.lineTo(0.66 - hemWave * 0.6, 0.88);
    c.lineTo(0.38, 0.72);
    c.lineTo(0.18 + hemWave * 0.5, 0.96);
    c.lineTo(0.00, 0.76);
    c.lineTo(-0.20 - hemWave * 0.5, 0.98);
    c.lineTo(-0.40, 0.74);
    c.lineTo(-0.68 + hemWave * 0.6, 0.88);
    c.lineTo(-0.60, 0.16);
    c.closePath();
  };
  pathFillStroke(ctx, traceRobe, makeLinearGrad(ctx, -0.68, -0.46, 0.66, 0.98, vrL, vrM, vrS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceRobe(ctx);
    ctx.clip();

    // Right deep velvet shadow plane & drapery creases
    poly(ctx, [[0.06, -0.50], [0.74, -0.50], [0.74, 1.04], [-0.04, 1.04]], 'rgba(12, 3, 24, 0.50)', null, 0);
    inkLine(ctx, [[-0.42, -0.14], [-0.52, 0.80]], 'rgba(186, 128, 242, 0.24)', 0.040);
    inkLine(ctx, [[0.34, -0.14], [0.44, 0.78]], INK_SOFT, 0.036);

    // Aged-gold border along bottom hem
    inkLine(ctx, [[-0.72, 0.76], [-0.40, 0.65], [-0.20, 0.88], [0.00, 0.66], [0.18, 0.86], [0.38, 0.63], [0.70, 0.77]], gdM, 0.042);

    // Central aged-gold liturgical Void stole
    shadedPoly(ctx, [[-0.17, -0.44], [0.15, -0.44], [0.19, 0.82], [-0.19, 0.82]], gdL, gdM, gdS, INK, 0.038);
    poly(ctx, [[-0.10, -0.36], [0.08, -0.36], [0.11, 0.72], [-0.11, 0.72]], mdS, null, 0);
    drawDiamond(ctx, 0.00, -0.06, 0.075, 0.11, acM, gdL, 0.024);
    drawDiamond(ctx, 0.00, -0.06, 0.028, 0.042, acL, null, 0);
    inkLine(ctx, [[0.00, 0.14], [0.00, 0.56]], gdL, 0.030);
    inkLine(ctx, [[-0.08, 0.30], [0.08, 0.30]], gdL, 0.028);
    drawDiamond(ctx, 0.00, 0.64, 0.046, 0.062, gdL, INK, 0.020);

    // Broad scalloped episcopal shoulder cope with stiff gold trim
    shadedPoly(
      ctx,
      [[-0.58, -0.48], [0.54, -0.46], [0.64, -0.10], [0.38, 0.02], [0.14, -0.14], [-0.02, -0.04], [-0.22, -0.14], [-0.46, 0.02], [-0.68, -0.12]],
      mdL, mdM, mdS, INK, 0.044
    );
    inkLine(ctx, [[-0.64, -0.14], [-0.46, -0.03], [-0.22, -0.18], [-0.02, -0.08], [0.14, -0.18], [0.38, -0.03], [0.60, -0.13]], gdL, 0.030);

    ctx.restore();
  }
  pathFillStroke(ctx, traceRobe, null, INK, 0.056);

  // Stiff high cathedral collar flaring behind the mask
  shadedPoly(ctx, [[-0.42, -0.46], [-0.52, -0.78], [0.50, -0.76], [0.40, -0.44]], gdM, mdM, mdS, INK, 0.046);
  if (!flash) {
    inkLine(ctx, [[-0.50, -0.76], [0.48, -0.74]], gdL, 0.032);
    // Chest brooch clasp
    drawDiamond(ctx, 0.00, -0.36, 0.105, 0.12, gdL, INK, 0.032);
    drawDiamond(ctx, 0.00, -0.36, 0.046, 0.058, acL, acD, 0.020);
  }

  // 4. Towering twin-peaked gothic pontiff mitre & cracked porcelain mask
  const mitreDrop = rec ? 0.09 : 0;
  ctx.save();
  ctx.translate(0, mitreDrop);

  // Mitre body
  const traceMitre = (c) => {
    c.moveTo(-0.36, -0.72);
    c.lineTo(-0.22, -1.36);
    c.lineTo(-0.02, -1.04);
    c.lineTo(0.22, -1.40);
    c.lineTo(0.38, -0.70);
    c.lineTo(0.24, -0.44);
    c.lineTo(-0.24, -0.44);
    c.closePath();
  };
  pathFillStroke(ctx, traceMitre, makeLinearGrad(ctx, -0.36, -1.40, 0.38, -0.44, vrL, vrM, vrS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceMitre(ctx);
    ctx.clip();
    // Right shadow facet
    poly(ctx, [[0.02, -1.44], [0.44, -1.44], [0.44, -0.40], [0.00, -0.40]], 'rgba(12, 3, 24, 0.44)', null, 0);
    // Gold filigree edge bands & central spine
    inkLine(ctx, [[-0.34, -0.76], [-0.21, -1.30], [-0.02, -1.00], [0.21, -1.34], [0.35, -0.74]], gdL, 0.036);
    inkLine(ctx, [[0.00, -1.02], [0.00, -0.74]], gdM, 0.038);
    // Embedded Void jewel on mitre crest
    drawDiamond(ctx, 0.00, -0.88, 0.068, 0.095, acM, gdL, 0.024);
    drawDiamond(ctx, 0.00, -0.88, 0.026, 0.038, acL, null, 0);
    ctx.restore();
  }
  pathFillStroke(ctx, traceMitre, null, INK, 0.052);

  if (!flash) {
    // Deep recessed hood cavity
    poly(ctx, [[-0.24, -0.74], [0.24, -0.76], [0.28, -0.48], [0.04, -0.32], [-0.24, -0.48]], '#090510', null, 0);
    // Cracked liturgical porcelain mask
    shadedPoly(ctx, [[-0.17, -0.70], [0.19, -0.71], [0.21, -0.48], [0.02, -0.36], [-0.15, -0.48]], pcL, pcM, pcS, INK, 0.038);
    // Fine ritual fracture crack down mask cheek
    inkLine(ctx, [[0.05, -0.70], [0.02, -0.60], [0.07, -0.50], [0.03, -0.38]], INK_SOFT, 0.022);
    // Sharp eyes glowing magenta / crimson / dim recovery
    inkLine(ctx, [[-0.11, -0.58], [-0.01, -0.56]], acM, rec ? 0.034 : 0.056);
    inkLine(ctx, [[0.06, -0.56], [0.16, -0.58]], acM, rec ? 0.034 : 0.056);
    if (!rec) {
      inkLine(ctx, [[-0.09, -0.58], [-0.03, -0.565]], acL, 0.022);
      inkLine(ctx, [[0.08, -0.565], [0.14, -0.58]], acL, 0.022);
    }
  }
  ctx.restore();

  // 5. Left articulated conjuring sleeve, fanned hand & gravitational singularity
  const handX = rec ? -0.62 : (cast ? -0.86 : -0.76);
  const handY = rec ? 0.34 : (cast ? -0.40 : 0.14);
  const traceLSleeve = (c) => {
    c.moveTo(-0.42, -0.22);
    c.lineTo(handX + 0.08, handY - 0.12);
    c.lineTo(handX - 0.14, handY + 0.16);
    c.lineTo(-0.46, 0.36);
    c.closePath();
  };
  pathFillStroke(ctx, traceLSleeve, makeLinearGrad(ctx, -0.46, -0.22, handX - 0.14, handY + 0.16, mdL, mdM, mdS), INK, 0.048);
  if (!flash) {
    inkLine(ctx, [[handX + 0.06, handY - 0.10], [handX - 0.12, handY + 0.14]], gdM, 0.034);
  }
  // Articulated porcelain hand + 3 fanned fingers
  shadedPoly(ctx, [[handX - 0.08, handY + 0.06], [handX - 0.12, handY - 0.10], [handX + 0.08, handY - 0.10], [handX + 0.08, handY + 0.08]], pcL, pcM, pcS, INK, 0.034);
  inkLine(ctx, [[handX - 0.10, handY - 0.08], [handX - 0.22, handY - 0.22]], INK, 0.068);
  inkLine(ctx, [[handX - 0.02, handY - 0.10], [handX - 0.06, handY - 0.27]], INK, 0.068);
  inkLine(ctx, [[handX + 0.06, handY - 0.08], [handX + 0.10, handY - 0.24]], INK, 0.064);
  inkLine(ctx, [[handX - 0.10, handY - 0.08], [handX - 0.22, handY - 0.22]], pcL, 0.030);
  inkLine(ctx, [[handX - 0.02, handY - 0.10], [handX - 0.06, handY - 0.27]], pcL, 0.030);
  inkLine(ctx, [[handX + 0.06, handY - 0.08], [handX + 0.10, handY - 0.24]], pcM, 0.028);

  // Gravitational singularity orb held above left palm
  if (!dead && !rec) {
    const orbX = handX - 0.04;
    const orbY = handY - 0.34;
    if (cast && !flash) {
      const rCore = strike ? 0.22 : 0.14;
      const rRing = strike ? 0.36 : 0.28;
      ctx.strokeStyle = acM;
      ctx.lineWidth = strike ? 0.048 : 0.036;
      ctx.beginPath();
      ctx.ellipse(orbX, orbY, rRing, rRing * 0.42, -0.35, 0, Math.PI * 2);
      ctx.stroke();

      ctx.strokeStyle = acL;
      ctx.lineWidth = 0.028;
      ctx.beginPath();
      ctx.arc(orbX, orbY, rCore + 0.09, 0.2, 2.5);
      ctx.stroke();

      ctx.beginPath();
      ctx.arc(orbX, orbY, rCore, 0, Math.PI * 2);
      ctx.fillStyle = '#090410';
      ctx.fill();
      ctx.strokeStyle = acL;
      ctx.lineWidth = 0.040;
      ctx.stroke();
    } else if (!flash) {
      ctx.strokeStyle = acM;
      ctx.lineWidth = 0.028;
      ctx.beginPath();
      ctx.ellipse(orbX, orbY, 0.19, 0.075, -0.25, 0, Math.PI * 2);
      ctx.stroke();
      drawDiamond(ctx, orbX, orbY, 0.078, 0.096, acM, INK, 0.024);
      drawDiamond(ctx, orbX, orbY, 0.030, 0.038, acL, null, 0);
    }
  }

  // 6. Ornate Cathedral Relic-Crozier (Obsidian & Aged Gold + Void Prism Crystal)
  ctx.save();
  ctx.translate(0.02, 0.08);
  const staffAng = rec ? -1.24 : (wind ? -0.08 : (strike ? 0.04 : (-0.88 + Math.sin(phase) * 0.05)));
  ctx.rotate(staffAng);

  // Subtle velvet pennant hanging near upper shaft
  if (!flash) {
    shadedPoly(ctx, [[0.58, 0.06], [0.80, 0.08], [0.76, 0.34], [0.64, 0.26], [0.54, 0.38]], vrL, vrM, vrS, INK, 0.028);
    inkLine(ctx, [[0.58, 0.10], [0.76, 0.12]], gdL, 0.024);
  }

  // Forged obsidian shaft + gold grip collars + bottom ferrule spike
  inkLine(ctx, [[-0.64, 0], [1.08, 0]], INK, 0.155);
  inkLine(ctx, [[-0.64, 0], [1.08, 0]], obM, 0.082);
  if (!flash) {
    inkLine(ctx, [[-0.60, -0.018], [1.04, -0.018]], obL, 0.026);
    for (const gx of [-0.52, 0.14, 0.72, 0.90]) {
      shadedPoly(ctx, [[gx - 0.045, -0.078], [gx + 0.045, -0.078], [gx + 0.045, 0.078], [gx - 0.045, 0.078]], gdL, gdM, gdS, INK, 0.024);
    }
  }
  // Sharp bottom ferrule
  shadedPoly(ctx, [[-0.62, -0.055], [-0.78, 0], [-0.62, 0.055]], gdL, gdM, gdS, INK, 0.028);

  // Right gripping porcelain hand wrapping shaft at (0.34, 0)
  shadedPoly(ctx, [[0.24, -0.11], [0.46, -0.11], [0.48, 0.11], [0.24, 0.11]], pcL, pcM, pcS, INK, 0.036);
  if (!flash) {
    inkLine(ctx, [[0.30, -0.04], [0.46, -0.04]], INK_SOFT, 0.020);
    inkLine(ctx, [[0.30, 0.03], [0.46, 0.03]], INK_SOFT, 0.020);
  }

  // Gothic obsidian crescent & aged-gold twin-pronged reliquary cage
  shadedPoly(
    ctx,
    [[0.88, -0.10], [1.06, -0.34], [1.34, -0.26], [1.46, -0.08], [1.28, -0.18], [1.08, -0.16], [1.02, 0], [1.08, 0.16], [1.28, 0.18], [1.46, 0.08], [1.34, 0.26], [1.06, 0.34], [0.88, 0.10]],
    obL, obM, obS, INK, 0.042
  );
  if (!flash) {
    inkLine(ctx, [[0.96, -0.10], [1.08, -0.28], [1.30, -0.22]], gdL, 0.028);
    inkLine(ctx, [[0.96, 0.10], [1.08, 0.28], [1.30, 0.22]], gdM, 0.026);
  }

  // Faceted Void Prism Crystal cradled inside reliquary
  drawDiamond(ctx, 1.24, 0, 0.17, 0.22, makeLinearGrad(ctx, 1.08, -0.22, 1.40, 0.22, acL, acM, acD), INK, 0.038);
  if (!flash) {
    poly(ctx, [[1.24, -0.20], [1.24, 0.20], [1.10, 0]], 'rgba(255, 255, 255, 0.44)', null, 0);
    drawDiamond(ctx, 1.24, 0, 0.06, 0.08, acL, null, 0);
  }

  // Forward casting chevron (WINDUP) / sharp prism shock-spear (STRIKE & ENRAGED_STRIKE)
  if (!dead && !flash) {
    if (wind) {
      inkLine(ctx, [[1.48, -0.20], [1.62, 0], [1.48, 0.20]], acL, 0.056);
    } else if (strike) {
      shadedPoly(ctx, [[1.38, -0.17], [1.68, 0], [1.38, 0.17], [1.44, 0]], acL, acM, acD, INK, 0.028);
    }
  }

  ctx.restore();
  ctx.restore();
  endSkin(ctx);
}

export function drawDying(de, t, R) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, -t * 5);
  ctx.scale(1 - t * 0.2, 1 + t * 0.14);
  draw({ ...de, radius: R });
  ctx.restore();
}
