/**
 * love-app/tools/skins/minibosses/mobileHive.mjs
 * #7 — Colmeia Móvel (MOBILE_HIVE) — MINIBOSS (Lote 2 Finale: Enxame Vampírico & Alados)
 * Neo-Arcane / Gothic Ink overhaul:
 * - Organic suspended chitin hive/cocoon evolving Lote 2's vampiric wing grammar
 * - Articulated chitin wing-arms with thumb spurs & clipped concave crimson-wine leather
 *   membranes (zero "dog-ear" L-flaps, zero rib overflow!)
 * - Overlapping teal-jade chitin armor plates, dorsal horn-crown spines & lower brood gland
 * - Deep beveled hexagonal brood cells (chartreuse-amber normal/WINDUP, crimson ENRAGED,
 *   darkened empty RECOVERY)
 * - Chitin-ringed swarm aperture housing real miniature crimson bats (matching #5 BAT!)
 *   peeking out in CHASE/WINDUP/ENRAGED and bursting out in STRIKE/ENRAGED_STRIKE
 * - All 7 combat poses truly distinct (fixes legacy currentSkill baker bug!)
 *
 * Envelope guardrail: baseRadius=28, MB_CELL=256, prefScale=2.0714, maxHalf=120 px (2.069 u).
 * All pixels across all 7 poses stay inside [-1.92..+1.92] x [-1.84..+1.84] so
 * scaleFactor=2.0714 stays locked uniformly across every frame.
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

const CHITIN = ['#2ba38a', '#126356', '#072a27'];
const CHITIN_DARK = ['#196b5c', '#0b3d37', '#041a19'];
const CHITIN_REC = ['#1f6e5f', '#0d423b', '#051d1c'];
const CHITIN_REC_DARK = ['#144c42', '#092a26', '#031212'];

const MEMB = ['#9e1f3d', '#5c0e24', '#220612'];
const MEMB_SHADE = ['#4a0e20', '#290714', '#13040a'];
const MEMB_HOT = ['#c92448', '#78102b', '#2e0614'];
const MEMB_HOT_SHADE = ['#631026', '#360816', '#18040b'];
const MEMB_REC = ['#591c2b', '#330e19', '#16050b'];
const MEMB_REC_SHADE = ['#300e18', '#1a070d', '#0c0306'];

const BONE = [BONE_LIGHT, BONE_MID, BONE_DARK];

function getPalettes(opts) {
  const { enraged, windup, recovery, flash } = opts;
  const body = flashRamp(flash, ...(recovery ? CHITIN_REC : CHITIN));
  const dark = flashRamp(flash, ...(recovery ? CHITIN_REC_DARK : CHITIN_DARK));
  const bone = flashRamp(flash, ...BONE);

  let membSrc = MEMB;
  let membShadeSrc = MEMB_SHADE;
  if (enraged || windup) {
    membSrc = MEMB_HOT;
    membShadeSrc = MEMB_HOT_SHADE;
  } else if (recovery) {
    membSrc = MEMB_REC;
    membShadeSrc = MEMB_REC_SHADE;
  }
  const memb = flashRamp(flash, ...membSrc);
  const membShade = flashRamp(flash, ...membShadeSrc);

  let cell;
  if (flash) {
    cell = { fill: '#ffffff', core: '#ffffff', rim: '#eef6ff', vein: '#ffffff', veinCore: '#ffffff' };
  } else if (recovery) {
    cell = { fill: '#1f4d43', core: null, rim: '#11302a', vein: '#102b26', veinCore: null };
  } else if (enraged) {
    cell = { fill: '#ff2e50', core: '#ffe0d6', rim: '#6e0c20', vein: '#ff2e50', veinCore: '#ffd6de' };
  } else if (windup) {
    cell = { fill: '#d2ff4d', core: '#fff8c4', rim: '#3f6b18', vein: '#baff36', veinCore: '#f6ffd6' };
  } else {
    cell = { fill: '#9fe03a', core: '#f4ffbd', rim: '#2e5415', vein: '#1a473e', veinCore: null };
  }

  return { body, dark, bone, memb, membShade, cell };
}

function drawWing(ctx, side, cfg, pal, opts) {
  const { flash, enraged, windup, recovery } = opts;
  ctx.save();
  ctx.scale(side, 1);

  const [dL, dM, dS] = pal.dark;
  const [mL, mM, mS] = pal.memb;
  const [msL, msM, msS] = pal.membShade;
  const [cL, cM, cS] = pal.bone;

  const shX = 0.42, shY = -0.34;
  const { elX, elY, tpX, tpY, f1X, f1Y, f2X, f2Y } = cfg;
  const hipX = 0.36, hipY = 0.32;
  const notched = side === -1;

  const traceMembrane = (c) => {
    c.moveTo(shX, shY);
    c.quadraticCurveTo((shX + elX) * 0.5, (shY + elY) * 0.5 - 0.10, elX, elY);
    c.quadraticCurveTo((elX + tpX) * 0.5, (elY + tpY) * 0.5 - 0.10, tpX, tpY);
    if (notched) {
      const mx = (tpX + f1X) * 0.5 - 0.04;
      const my = (tpY + f1Y) * 0.5;
      c.quadraticCurveTo(tpX * 0.78 + f1X * 0.22 - 0.04, tpY * 0.56 + f1Y * 0.44, mx, my);
      c.lineTo(mx - 0.11, my - 0.04);
      c.lineTo(mx - 0.03, my + 0.09);
      c.quadraticCurveTo(f1X + 0.02, f1Y - 0.06, f1X, f1Y);
    } else {
      c.quadraticCurveTo((tpX + f1X) * 0.5 - 0.04, (tpY + f1Y) * 0.5 - 0.02, f1X, f1Y);
    }
    c.quadraticCurveTo((f1X + f2X) * 0.5 - 0.04, (f1Y + f2Y) * 0.5 - 0.12, f2X, f2Y);
    c.quadraticCurveTo((f2X + hipX) * 0.5 - 0.02, (f2Y + hipY) * 0.5 - 0.14, hipX, hipY);
    c.closePath();
  };

  // 1. Curved scalloped vampiric leather membrane
  pathFillStroke(
    ctx,
    traceMembrane,
    makeLinearGrad(ctx, shX, Math.min(elY, tpY), tpX * 0.92, f2Y, mL, mM, mS),
    INK,
    0.058
  );

  // Clip inner shadow fold & phalanges STRICTLY inside membrane
  ctx.save();
  ctx.beginPath();
  traceMembrane(ctx);
  ctx.clip();

  if (!flash) {
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(shX + 0.02, shY + 0.06);
        c.lineTo(elX - 0.02, elY + 0.08);
        c.lineTo(f2X, f2Y - 0.04);
        c.quadraticCurveTo((f2X + hipX) * 0.5 - 0.03, (f2Y + hipY) * 0.5 - 0.12, hipX, hipY - 0.02);
        c.closePath();
      },
      makeLinearGrad(ctx, shX, shY, f2X, f2Y, msL, msM, msS),
      null,
      0
    );

    inkLine(
      ctx,
      [[elX + 0.05, elY + 0.06], [(elX + tpX) * 0.58, (elY + tpY) * 0.5 + 0.03]],
      enraged || windup ? 'rgba(255, 198, 208, 0.45)' : recovery ? 'rgba(180, 118, 132, 0.22)' : 'rgba(240, 146, 168, 0.32)',
      0.03
    );
  }

  const drawRib = (x1, y1, x2, y2, w) => {
    ctx.beginPath();
    ctx.moveTo(x1, y1);
    ctx.lineTo(x2, y2);
    ctx.strokeStyle = flash ? '#ffffff' : INK;
    ctx.lineWidth = w + 0.034;
    ctx.stroke();
    ctx.strokeStyle = flash ? '#eef6ff' : dM;
    ctx.lineWidth = w;
    ctx.stroke();
  };
  drawRib(elX, elY + 0.03, f1X, f1Y, 0.034);
  drawRib(elX - 0.02, elY + 0.04, f2X, f2Y, 0.03);
  ctx.restore();

  // Re-stroke crisp outer membrane contour
  ctx.beginPath();
  traceMembrane(ctx);
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.058;
  ctx.stroke();

  // 2. Sculpted chitin leading wing arm
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(shX - 0.04, shY + 0.06);
      c.quadraticCurveTo((shX + elX) * 0.5 - 0.03, (shY + elY) * 0.5 - 0.13, elX - 0.04, elY - 0.09);
      c.lineTo(elX + 0.08, elY - 0.05);
      c.quadraticCurveTo((elX + tpX) * 0.5, (elY + tpY) * 0.5 - 0.10, tpX, tpY);
      c.quadraticCurveTo((elX + tpX) * 0.5, (elY + tpY) * 0.5, elX + 0.03, elY + 0.06);
      c.quadraticCurveTo((shX + elX) * 0.5, (shY + elY) * 0.5 + 0.02, shX + 0.04, shY + 0.12);
      c.closePath();
    },
    makeLinearGrad(ctx, shX, Math.min(elY, tpY) - 0.08, tpX, elY + 0.10, dL, dM, dS),
    INK,
    0.048
  );

  // 3. Curved bone-chitin elbow spur / thumb claw
  shadedPoly(
    ctx,
    [[elX - 0.07, elY - 0.03], [elX + 0.06, elY - 0.28], [elX + 0.10, elY - 0.01]],
    cL, cM, cS, INK, 0.036
  );

  if (!flash) {
    inkLine(ctx, [[shX + 0.05, shY - 0.03], [elX - 0.02, elY - 0.04]], 'rgba(130, 224, 200, 0.34)', 0.022);
  }

  ctx.restore();
}

function drawMiniBat(ctx, x, y, sc, wingTilt, flash) {
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(sc, sc);
  const wCol = flash ? '#ffffff' : '#e6284a';
  const wDark = flash ? '#eef6ff' : '#7d0e26';

  // Left & right curved vampire bat wings
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.06, -0.02);
        c.quadraticCurveTo(0.24, -0.32 + wingTilt, 0.52, -0.22 + wingTilt);
        c.quadraticCurveTo(0.42, 0.02 + wingTilt * 0.4, 0.32, 0.14);
        c.quadraticCurveTo(0.18, 0.04, 0.06, 0.08);
        c.closePath();
      },
      makeLinearGrad(ctx, 0.06, -0.24, 0.50, 0.14, wCol, wDark, '#360612'),
      INK,
      0.048
    );
    ctx.restore();
  }
  // Tiny pointed ears & fuzzy head/body
  poly(ctx, [[-0.08, -0.08], [-0.14, -0.26], [-0.02, -0.12]], flash ? '#ffffff' : '#3a1020', INK, 0.036);
  poly(ctx, [[0.08, -0.08], [0.14, -0.26], [0.02, -0.12]], flash ? '#ffffff' : '#3a1020', INK, 0.036);
  poly(ctx, [[-0.10, -0.10], [0.10, -0.10], [0.12, 0.10], [0, 0.20], [-0.12, 0.10]], flash ? '#ffffff' : '#4a1428', INK, 0.04);

  if (!flash) {
    // Crisp amber predatory eyes matching #5 BAT
    poly(ctx, [[-0.07, -0.04], [-0.02, -0.06], [-0.02, -0.01]], '#ffbe38', null, 0);
    poly(ctx, [[0.07, -0.04], [0.02, -0.06], [0.02, -0.01]], '#ffbe38', null, 0);
  }
  ctx.restore();
}

function drawHexCell(ctx, cx, cy, r, pal, opts) {
  const { flash, recovery } = opts;
  const pts = [];
  for (let i = 0; i < 6; i++) {
    const a = (Math.PI / 3) * i - Math.PI / 6;
    pts.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]);
  }
  // Outer dark chitin rim
  poly(ctx, pts, flash ? '#eef6ff' : '#092422', INK, 0.032);

  if (!flash) {
    const inner = pts.map(([x, y]) => [cx + (x - cx) * 0.72, cy + (y - cy) * 0.72]);
    poly(ctx, inner, pal.cell.fill, pal.cell.rim, 0.018);
    if (pal.cell.core && !recovery) {
      poly(
        ctx,
        [[cx - r * 0.28, cy - r * 0.22], [cx + r * 0.08, cy - r * 0.30], [cx + r * 0.14, cy - r * 0.02], [cx - r * 0.18, cy + r * 0.06]],
        pal.cell.core,
        null,
        0
      );
    }
    // Lower-left beveled rim highlight
    inkLine(ctx, [pts[3], pts[2]], 'rgba(130, 224, 200, 0.35)', 0.018);
  }
}

function drawCarapace(ctx, pal, opts) {
  const { flash, enraged, windup, recovery } = opts;
  const [bL, bM, bS] = pal.body;
  const [dL, dM, dS] = pal.dark;

  // 1. Dorsal crown of curved chitin horn-spines
  shadedPoly(ctx, [[-0.24, -0.78], [-0.46, -1.16], [-0.08, -0.88]], dL, dM, dS, INK, 0.044);
  shadedPoly(ctx, [[0.14, -0.82], [0.34, -1.18], [0.34, -0.76]], dL, dM, dS, INK, 0.044);
  shadedPoly(ctx, [[-0.08, -0.86], [-0.02, -1.26], [0.14, -0.84]], bL, dM, dS, INK, 0.046);

  // 2. Lower brood gland / stinger spur
  shadedPoly(
    ctx,
    [[-0.24, 0.78], [0.22, 0.76], [0.08, 1.14], [-0.04, 1.24], [-0.14, 1.06]],
    dL, dM, dS, INK, 0.046
  );

  // 3. Main organic suspended cocoon / hive shell
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.34, -0.84);
      c.quadraticCurveTo(0.02, -1.00, 0.40, -0.80);
      c.quadraticCurveTo(0.76, -0.56, 0.80, 0.0);
      c.quadraticCurveTo(0.74, 0.56, 0.34, 0.84);
      c.quadraticCurveTo(0.02, 1.02, -0.32, 0.82);
      c.quadraticCurveTo(-0.78, 0.52, -0.80, -0.02);
      c.quadraticCurveTo(-0.76, -0.56, -0.34, -0.84);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.68, -0.86, 0.72, 0.88, bL, bM, bS),
    INK,
    0.058
  );

  if (!flash) {
    // Cool right/lower underside shadow crescent
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.56, 0.38);
        c.quadraticCurveTo(-0.18, 0.82, 0.34, 0.80);
        c.quadraticCurveTo(0.70, 0.54, 0.76, 0.04);
        c.quadraticCurveTo(0.54, 0.48, 0.02, 0.62);
        c.quadraticCurveTo(-0.36, 0.58, -0.56, 0.38);
        c.closePath();
      },
      'rgba(4, 18, 18, 0.42)',
      null,
      0
    );

    // 4. Overlapping curved chitin armor plate seams (stop gently inside shell; glow in ENRAGED / WINDUP!)
    const drawSeam = (pts) => {
      if (pal.cell.veinCore) {
        inkLine(ctx, pts, pal.cell.vein, 0.048);
        inkLine(ctx, pts, pal.cell.veinCore, 0.016);
      } else {
        inkLine(ctx, pts, '#06201f', 0.044);
        inkLine(ctx, pts.map(([x, y]) => [x, y - 0.025]), 'rgba(130, 224, 200, 0.28)', 0.018);
      }
    };
    drawSeam([[-0.60, -0.36], [-0.14, -0.46], [0.40, -0.36]]);
    drawSeam([[-0.64, 0.26], [-0.08, 0.36], [0.48, 0.26]]);
    drawSeam([[-0.42, 0.62], [0.02, 0.72], [0.34, 0.60]]);

    // Organic side chitin armor plates flanking the egg silhouette
    shadedPoly(ctx, [[-0.80, -0.22], [-0.66, -0.46], [-0.60, -0.02], [-0.72, 0.16]], dL, dM, dS, INK, 0.042);
    shadedPoly(ctx, [[-0.72, 0.22], [-0.58, 0.18], [-0.46, 0.56], [-0.60, 0.48]], dL, dM, dS, INK, 0.04);

    // Top-left specular highlight rim along carapace dome
    inkLine(ctx, [[-0.58, -0.52], [-0.26, -0.78], [0.16, -0.82]], 'rgba(164, 240, 218, 0.38)', 0.026);
    if (enraged) {
      // Extra stress-fractures blazing crimson during ENRAGED
      inkLine(ctx, [[-0.22, -0.54], [-0.08, -0.22], [-0.26, 0.04]], pal.cell.vein, 0.04);
      inkLine(ctx, [[-0.22, -0.54], [-0.08, -0.22], [-0.26, 0.04]], pal.cell.veinCore, 0.014);
    }
  }

  // 5. Naturally clustered deep hexagonal brood cells nestled cleanly BETWEEN armor seams
  const cellScale = windup ? 1.08 : recovery ? 0.94 : 1.0;
  const cells = [
    [-0.36, -0.56, 0.105],
    [-0.08, -0.66, 0.10],
    [-0.48, -0.18, 0.115],
    [-0.22, -0.10, 0.10],
    [-0.44, 0.14, 0.11],
    [-0.20, 0.46, 0.10],
    [0.06, 0.52, 0.095],
  ];
  for (const [cx, cy, cr] of cells) {
    drawHexCell(ctx, cx, cy, cr * cellScale, pal, opts);
  }
}

function drawAperture(ctx, pal, opts) {
  const { flash, enraged, windup, strike, recovery } = opts;
  const [dL, dM, dS] = pal.dark;
  const gape = strike ? 0.12 : windup ? 0.08 : enraged ? 0.06 : recovery ? -0.09 : 0.0;

  ctx.save();
  ctx.translate(0.50, 0.0);

  // Outer chitin collar framing the womb opening
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.26, -0.34 - gape * 0.7);
      c.lineTo(0.24, -0.44 - gape);
      c.quadraticCurveTo(0.52, -0.26 - gape * 0.5, 0.52, 0);
      c.quadraticCurveTo(0.52, 0.26 + gape * 0.5, 0.24, 0.44 + gape);
      c.lineTo(-0.26, 0.34 + gape * 0.7);
      c.quadraticCurveTo(-0.42, 0, -0.26, -0.34 - gape * 0.7);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.36, -0.42, 0.48, 0.42, dL, dM, dS),
    INK,
    0.052
  );

  // Deep dark interior brood cavity
  if (!flash) {
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(-0.14, -0.24 - gape * 0.6);
        c.lineTo(0.20, -0.30 - gape * 0.8);
        c.quadraticCurveTo(0.40, -0.14 - gape * 0.4, 0.40, 0);
        c.quadraticCurveTo(0.40, 0.14 + gape * 0.4, 0.20, 0.30 + gape * 0.8);
        c.lineTo(-0.14, 0.24 + gape * 0.6);
        c.quadraticCurveTo(-0.26, 0, -0.14, -0.24 - gape * 0.6);
        c.closePath();
      },
      recovery ? '#061212' : enraged ? '#24040e' : '#0b0510',
      INK,
      0.036
    );
  }

  // Rim mandible tooth-plates clamping upper & lower lips
  for (const side of [-1, 1]) {
    shadedPoly(
      ctx,
      [[0.10, side * (0.28 + gape * 0.6)], [0.24, side * (0.14 + gape * 0.5)], [0.30, side * (0.28 + gape * 0.6)]],
      pal.bone[0], pal.bone[1], pal.bone[2], INK, 0.026
    );
  }

  // Miniature crimson bats living inside (matching #5 BAT!)
  if (recovery) {
    // Darkened aperture with barely visible tucked outline
    if (!flash) {
      drawMiniBat(ctx, 0.12, 0.02, 0.26, 0.08, false);
    }
  } else if (strike) {
    // Bursting swarm: 2 crimson bats rushing cleanly out through the burst crescent!
    drawMiniBat(ctx, 0.34, -0.20, 0.46, -0.18, flash);
    drawMiniBat(ctx, 0.58, 0.18, 0.50, 0.10, flash);
  } else if (windup || enraged) {
    // Eagerly crowding the dilated opening
    drawMiniBat(ctx, 0.08, -0.12, 0.38, -0.06, flash);
    drawMiniBat(ctx, 0.20, 0.10, 0.38, 0.08, flash);
  } else {
    // Peeking from the hollow shadow
    drawMiniBat(ctx, 0.14, 0.0, 0.42, -0.04, flash);
  }

  // Outer rim highlight along upper lip
  if (!flash) {
    inkLine(ctx, [[-0.20, -0.32 - gape * 0.7], [0.20, -0.39 - gape]], 'rgba(130, 224, 200, 0.34)', 0.022);
  }

  ctx.restore();
}

function drawSwarmBurst(ctx, enraged, flash) {
  const outerCol = flash ? '#ffffff' : enraged ? '#ff2e50' : '#baff36';
  const innerCol = flash ? '#ffffff' : enraged ? '#ffe8c2' : '#f4ffd6';

  ctx.save();
  ctx.translate(0.96, 0.0);

  // Hand-inked expulsion shock crescent (stays well inside x <= 1.88!)
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.14, -0.62);
      c.quadraticCurveTo(0.84, 0.0, 0.14, 0.62);
      c.quadraticCurveTo(0.56, 0.0, 0.08, -0.48);
      c.closePath();
    },
    outerCol,
    INK,
    0.042
  );

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.22, -0.42);
      c.quadraticCurveTo(0.68, 0.0, 0.22, 0.42);
      c.quadraticCurveTo(0.48, 0.0, 0.18, -0.32);
      c.closePath();
    },
    innerCol,
    null,
    0
  );

  if (enraged && !flash) {
    poly(ctx, [[0.58, -0.44], [0.78, -0.52], [0.64, -0.34]], '#ffe6b8', INK, 0.024);
    poly(ctx, [[0.56, 0.42], [0.76, 0.50], [0.62, 0.32]], '#ff3d60', INK, 0.024);
  }

  ctx.restore();
}

function drawParts(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const action = dead ? 'DEAD' : (e.actionState || 'CHASE');
  const enraged = !dead && !!e.enraged;
  const windup = action === 'WINDUP';
  const strike = action === 'STRIKE';
  const recovery = action === 'RECOVERY';

  const opts = { enraged, windup, strike, recovery, flash };
  const pal = getPalettes(opts);

  // Two-stage heavy wingbeat (active on CHASE / ENRAGED; separates CHASE:0 vs CHASE:1 cleanly)
  const phase = dead ? 0 : fc * 0.14;
  const s = Math.sin(phase);
  const tipLag = Math.sin(phase - 0.55);

  let wingL, wingR;
  let bob = 0;
  let rot = 0;
  let sx = 1.0, sy = 1.0;

  if (windup) {
    // Swollen coil tilting back, wings raised tight ready to expel swarm
    wingL = { elX: 0.88, elY: -1.10, tpX: 1.48, tpY: -1.36, f1X: 1.24, f1Y: -0.22, f2X: 0.82, f2Y: 0.28 };
    wingR = wingL;
    bob = -0.06;
    rot = -0.08;
    sx = 1.05;
    sy = 0.96;
  } else if (strike) {
    // Forward surge ejecting bats & burst crescent!
    wingL = { elX: 0.98, elY: -0.92, tpX: 1.66, tpY: -1.16, f1X: 1.40, f1Y: -0.10, f2X: 0.90, f2Y: 0.40 };
    wingR = { elX: 0.84, elY: -0.82, tpX: 1.38, tpY: -1.04, f1X: 1.16, f1Y: -0.16, f2X: 0.78, f2Y: 0.26 };
    bob = 0.02;
    rot = enraged ? 0.10 : 0.07;
    sx = enraged ? 1.03 : 1.0;
    sy = enraged ? 1.02 : 1.0;
  } else if (recovery) {
    // Deflated drooping punish window
    wingL = { elX: 0.82, elY: -0.34, tpX: 1.28, tpY: -0.10, f1X: 1.06, f1Y: 0.50, f2X: 0.70, f2Y: 0.64 };
    wingR = wingL;
    bob = 0.14;
    rot = 0.04;
    sx = 0.95;
    sy = 1.04;
  } else {
    const elOff = s * 0.22;
    const tipOff = tipLag * 0.34;
    const spread = enraged ? 1.06 : 1.0;
    wingL = {
      elX: 0.98 * spread, elY: -0.84 + elOff,
      tpX: (1.68 - Math.max(0, -s) * 0.10) * spread, tpY: -0.98 + tipOff,
      f1X: 1.40 * spread, f1Y: -0.06 + tipOff * 0.5,
      f2X: 0.90 * spread, f2Y: 0.42 + elOff * 0.32,
    };
    wingR = {
      elX: 0.92 * spread, elY: -0.88 + elOff,
      tpX: (1.56 - Math.max(0, -s) * 0.08) * spread, tpY: -1.02 + tipOff,
      f1X: 1.30 * spread, f1Y: -0.22 + tipOff * 0.45,
      f2X: 0.86 * spread, f2Y: 0.22 + elOff * 0.3,
    };
    bob = -s * 0.06;
    const breathe = 1 + Math.sin(phase * 2) * 0.02;
    sx = (enraged ? 1.04 : 1.0) * breathe;
    sy = (enraged ? 1.04 : 1.0) / breathe;
  }

  beginSkin(ctx, e);
  ctx.translate(0, bob);
  if (sx !== 1.0 || sy !== 1.0) ctx.scale(sx, sy);
  if (rot !== 0) ctx.rotate(rot);

  drawWing(ctx, -1, wingL, pal, opts);
  drawWing(ctx, 1, wingR, pal, opts);
  drawCarapace(ctx, pal, opts);
  drawAperture(ctx, pal, opts);
  if (strike) {
    drawSwarmBurst(ctx, enraged, flash);
  }

  endSkin(ctx);
}

export const animationFrequency = 0.14;
export function draw(e) {
  drawParts(e);
}
export function drawBody(e) {
  drawParts(e);
}
export function drawLive() {}
