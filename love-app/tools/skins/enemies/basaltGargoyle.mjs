/**
 * love-app/tools/skins/enemies/basaltGargoyle.mjs
 * #26 — Gárgula de Basalto (BASALT_GARGOYLE) — Lote 6: Colossos de Pedra, Basalto & Ferro Oxidado (2/4)
 * Neo-Arcane / Gothic Ink overhaul ("Sentinela Petrificada dos Portais"):
 * - Volcanic columnar basalt guardian (common cousin of BLOOD_GARGOYLE #6, 100% distinct in dark
 *   charcoal basalt + contained amber magma fissures instead of crimson leather membranes!)
 * - Articulated carved-basalt bat wings with thumb-claws, tapered stone fingers & scalloped faceted
 *   stone plates (zero origami triangles!), sweeping broadly across CHASE:0..5
 * - Sculpted broad-shouldered torso (100% clipped ctx.clip() + INK re-stroke!) with branched volcanic
 *   sternum magma crack, muscular stone arms & fanned raptor talons + short spade stone tail
 * - Fierce carved imperial gargoyle head (outward-swept stone horns, ridged brow, snarling fanged
 *   snout & deep recessed amber slit eyes — replaces legacy robot box face!)
 * - All 9 frames truly distinct:
 *   - CHASE:0..5: heavy expressive wingbeat + opposite body bob
 *   - WINDUP:0: wings flared high/wide exposing blazing magma chest veins
 *   - STRIKE:0: tucked dive wings + lunging clawed arms with crisp amber slash arcs
 *   - STONE:0: pale-granite closed-wing monolithic buckler fortress form (extinguished eye hollows!)
 *
 * Envelope guardrail: baseRadius=18, MOB_CELL=160, prefScale=2.1111, maxHalf=72 px (1.8947 R).
 * All pixels across all 9 frames stay strictly inside X ∈ [-1.66, +1.66], Y ∈ [-1.48, +1.24]
 * so scaleFactor=2.1111 locks uniformly.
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

export const animationFrequency = 0.25;

const BASALT_BODY = ['#6d7684', '#3d4552', '#171c24'];
const BASALT_DARK = ['#4b5360', '#272e3a', '#0f131a'];
const BASALT_WING = ['#596270', '#313945', '#131820'];
const STATUE_BODY = ['#b4bdc7', '#7b8592', '#3a424d'];
const STATUE_DARK = ['#87919e', '#555f6c', '#262c35'];
const MAGMA_AMBER = ['#fff2b2', '#ff8f24', '#b53a0c'];

function drawTail(ctx, stone, strike, bob, flash) {
  const [bdL, bdM, bdS] = flashRamp(flash, ...(stone ? STATUE_DARK : BASALT_DARK));
  const [bbL, bbM, bbS] = flashRamp(flash, ...(stone ? STATUE_BODY : BASALT_BODY));

  const tx = stone ? 0.28 : (strike ? -0.92 : -0.68);
  const ty = stone ? 0.72 : (strike ? 0.36 : 0.78 + bob * 0.6);

  const trace = (c) => {
    c.moveTo(0, 0.42 + bob);
    c.quadraticCurveTo(stone ? 0.14 : -0.44, 0.72 + bob, tx, ty);
    c.strokeStyle = INK;
    c.lineWidth = 0.17;
    c.stroke();
    c.strokeStyle = bdM;
    c.lineWidth = 0.085;
    c.stroke();
  };
  ctx.beginPath();
  trace(ctx);

  // Small angular stone spade tip
  if (!stone) {
    shadedPoly(
      ctx,
      [[tx + 0.04, ty - 0.08], [tx - 0.20, ty - 0.02], [tx - 0.06, ty + 0.14], [tx + 0.08, ty + 0.04]],
      bbL, bbM, bbS, INK, 0.036
    );
    if (!flash) {
      inkLine(ctx, [[tx, ty], [tx - 0.12, ty + 0.02]], bdL, 0.018);
    }
  }
}

function drawStoneWing(ctx, side, poseState, flap, flash) {
  const { windup, strike } = poseState;
  const [bwL, bwM, bwS] = flashRamp(flash, ...BASALT_WING);
  const [bdL, bdM, bdS] = flashRamp(flash, ...BASALT_DARK);
  const [bbL, bbM, bbS] = flashRamp(flash, ...BASALT_BODY);
  const [mL, mM] = flashRamp(flash, ...MAGMA_AMBER);

  const shX = side * 0.34;
  const shY = -0.26;

  let elbowX, elbowY, tipX, tipY, midTipX, midTipY, lowTipX, lowTipY, rootX, rootY;
  if (windup) {
    elbowX = side * 0.76; elbowY = -1.16;
    tipX = side * 1.54; tipY = -1.04;
    midTipX = side * 1.44; midTipY = -0.44;
    lowTipX = side * 1.06; lowTipY = -0.02;
    rootX = side * 0.38; rootY = 0.28;
  } else if (strike) {
    elbowX = side * 0.68; elbowY = -0.84;
    tipX = side * 1.24; tipY = -0.78;
    midTipX = side * 1.18; midTipY = -0.28;
    lowTipX = side * 0.88; lowTipY = 0.12;
    rootX = side * 0.32; rootY = 0.34;
  } else {
    elbowX = side * 0.76; elbowY = -0.94 + flap * 0.22;
    tipX = side * (1.44 - flap * 0.12); tipY = -0.58 + flap * 0.38;
    midTipX = side * (1.28 - flap * 0.08); midTipY = -0.04 + flap * 0.28;
    lowTipX = side * (0.94 - flap * 0.04); lowTipY = 0.28 + flap * 0.14;
    rootX = side * 0.32; rootY = 0.32;
  }

  // Faceted concave scalloped basalt wing plates
  const traceWing = (c) => {
    c.moveTo(shX, shY);
    c.lineTo(elbowX, elbowY);
    c.lineTo(tipX, tipY);
    c.quadraticCurveTo((tipX + midTipX) * 0.44, (tipY + midTipY) * 0.50, midTipX, midTipY);
    c.quadraticCurveTo((midTipX + lowTipX) * 0.45, (midTipY + lowTipY) * 0.48, lowTipX, lowTipY);
    c.quadraticCurveTo((lowTipX + rootX) * 0.48, (lowTipY + rootY) * 0.48, rootX, rootY);
    c.closePath();
  };
  const gx0 = side < 0 ? tipX : shX;
  const gx1 = side < 0 ? shX : tipX;
  pathFillStroke(ctx, traceWing, makeLinearGrad(ctx, gx0, elbowY, gx1, rootY, side < 0 ? bwL : bwM, bwM, bwS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceWing(ctx);
    ctx.clip();

    // Inner stone bevel facets & chiseled cracks
    poly(ctx, [[shX, shY], [elbowX, elbowY], [lowTipX, lowTipY], [rootX, rootY]], 'rgba(10, 14, 22, 0.28)', null, 0);
    poly(ctx, [[shX, shY], [elbowX, elbowY], [tipX, tipY], [elbowX * 0.85, elbowY * 0.65]], side < 0 ? 'rgba(165, 178, 196, 0.22)' : 'rgba(130, 142, 158, 0.14)', null, 0);

    // Subtle carved basalt wing-finger ribs
    inkLine(ctx, [[elbowX, elbowY], [midTipX, midTipY]], INK_SOFT, 0.045);
    inkLine(ctx, [[elbowX, elbowY], [lowTipX, lowTipY]], INK_SOFT, 0.042);

    // Chisel notches on plates
    inkLine(ctx, [[side * 0.96, (elbowY + lowTipY) * 0.52], [side * 1.12, (elbowY + lowTipY) * 0.46]], INK_SOFT, 0.024);

    // Faint glowing volcanic amber veins from wing roots (brighter on WINDUP/STRIKE)
    if (windup || strike) {
      inkLine(ctx, [[shX, shY + 0.06], [(shX + elbowX) * 0.55, (shY + elbowY) * 0.52]], mM, 0.04);
      inkLine(ctx, [[(shX + elbowX) * 0.55, (shY + elbowY) * 0.52], [(elbowX + midTipX) * 0.5, (elbowY + midTipY) * 0.5]], mL, 0.02);
    }

    ctx.restore();
  }
  pathFillStroke(ctx, traceWing, null, INK, 0.052);

  // Leading-edge carved basalt wing-arm bone ridge
  inkLine(ctx, [[shX, shY], [elbowX, elbowY], [tipX, tipY]], INK, 0.105);
  inkLine(ctx, [[shX, shY], [elbowX, elbowY], [tipX, tipY]], side < 0 ? bbL : bbM, 0.052);

  // Sharp carved stone thumb-claw at wing wrist apex
  const clawX = elbowX + side * 0.08;
  const clawY = elbowY - 0.20;
  shadedPoly(
    ctx,
    [[elbowX - side * 0.06, elbowY + 0.02], [clawX, clawY], [elbowX + side * 0.08, elbowY + 0.04]],
    bbL, bdM, bdS, INK, 0.036
  );
}

function drawLegs(ctx, stone, strike, bob, flash) {
  const [bbL, bbM, bbS] = flashRamp(flash, ...(stone ? STATUE_BODY : BASALT_BODY));
  const [bdL, bdM, bdS] = flashRamp(flash, ...(stone ? STATUE_DARK : BASALT_DARK));

  const lyOff = stone ? 0 : bob * 0.5;
  const spread = stone ? 0.42 : (strike ? 0.44 : 0.48);

  for (const side of [-1, 1]) {
    // Muscular crouched haunch
    shadedPoly(
      ctx,
      [[side * 0.16, 0.30 + lyOff], [side * 0.54, 0.24 + lyOff], [side * (spread + 0.16), 0.72 + lyOff], [side * 0.14, 0.76 + lyOff]],
      side < 0 ? bbL : bdL, side < 0 ? bbM : bdM, bdS, INK, 0.05
    );
    // Three fanned sharp carved stone talons (replaces legacy flat block feet!)
    for (const [ox, len] of [[-0.14, 0.18], [0.02, 0.22], [0.16, 0.16]]) {
      const cx = side * (spread + ox);
      const cy = 0.74 + lyOff;
      shadedPoly(
        ctx,
        [[cx - 0.06, cy], [cx + 0.06, cy], [cx + side * 0.04, cy + len]],
        bbL, bdM, '#0d1016', INK, 0.032
      );
    }
  }
}

function drawForearms(ctx, windup, strike, bob, flash) {
  const [bbL, bbM, bbS] = flashRamp(flash, ...BASALT_BODY);
  const [bdL, bdM, bdS] = flashRamp(flash, ...BASALT_DARK);
  const [mL, mM] = flashRamp(flash, ...MAGMA_AMBER);

  for (const side of [-1, 1]) {
    const shX = side * 0.42;
    const shY = -0.18 + bob;
    let handX, handY;
    if (windup) {
      handX = side * 0.68; handY = -0.44 + bob;
    } else if (strike) {
      handX = side === 1 ? 0.88 : 0.48;
      handY = side === 1 ? 0.22 : 0.36;
    } else {
      handX = side * 0.60; handY = 0.26 + bob;
    }

    const dx = handX - shX;
    const dy = handY - shY;
    const len = Math.hypot(dx, dy) || 1;
    const nx = (-dy / len) * 0.105;
    const ny = (dx / len) * 0.105;
    shadedPoly(
      ctx,
      [[shX + nx, shY + ny], [handX + nx * 0.85, handY + ny * 0.85], [handX - nx * 0.85, handY - ny * 0.85], [shX - nx, shY - ny]],
      side < 0 ? bbL : bdL, side < 0 ? bbM : bdM, bdS, INK, 0.046
    );

    // 3 curved basalt claws at wrist
    const clawDir = strike ? 1 : side;
    for (const cyOff of [-0.08, 0, 0.08]) {
      shadedPoly(
        ctx,
        [[handX, handY + cyOff - 0.035], [handX + clawDir * 0.18, handY + cyOff + (strike ? 0.05 : 0.10)], [handX - clawDir * 0.02, handY + cyOff + 0.05]],
        bbL, bbM, bbS, INK, 0.03
      );
    }
  }

  // Crisp amber claw slash arcs on STRIKE (well inside X <= 1.66)
  if (strike && !flash) {
    inkLine(ctx, [[0.74, -0.08], [1.06, 0.14], [0.96, 0.46]], mM, 0.068);
    inkLine(ctx, [[0.78, -0.04], [1.02, 0.14], [0.94, 0.40]], mL, 0.028);
    inkLine(ctx, [[0.56, 0.14], [0.80, 0.34], [0.70, 0.58]], mM, 0.046);
  }
}

function drawTorso(ctx, stone, windup, strike, bob, flash) {
  const [bbL, bbM, bbS] = flashRamp(flash, ...(stone ? STATUE_BODY : BASALT_BODY));
  const [mL, mM, mS] = flashRamp(flash, ...MAGMA_AMBER);

  const traceTorso = (c) => {
    c.moveTo(-0.56, -0.34 + bob);
    c.lineTo(-0.34, -0.50 + bob);
    c.lineTo(0.34, -0.50 + bob);
    c.lineTo(0.56, -0.34 + bob);
    c.lineTo(0.46, 0.24 + bob);
    c.lineTo(0.32, 0.58 + bob);
    c.lineTo(0, 0.72 + bob);
    c.lineTo(-0.32, 0.58 + bob);
    c.lineTo(-0.46, 0.24 + bob);
    c.closePath();
  };

  pathFillStroke(ctx, traceTorso, makeLinearGrad(ctx, -0.56, -0.50 + bob, 0.56, 0.72 + bob, bbL, bbM, bbS), null, 0);

  if (!flash) {
    ctx.save();
    ctx.beginPath();
    traceTorso(ctx);
    ctx.clip();

    // Cool right shadow facet
    poly(ctx, [[0.06, -0.54 + bob], [0.60, -0.54 + bob], [0.60, 0.76 + bob], [0.00, 0.76 + bob]], 'rgba(12, 16, 24, 0.42)', null, 0);
    // Sunlit top-left basalt bevel
    poly(ctx, [[-0.56, -0.34 + bob], [-0.34, -0.50 + bob], [0.16, -0.50 + bob], [0.06, -0.30 + bob], [-0.40, -0.26 + bob]], 'rgba(205, 214, 224, 0.24)', null, 0);
    // Sculpted pectoral ridge lines
    inkLine(ctx, [[-0.42, -0.06 + bob], [-0.04, 0.04 + bob], [0.42, -0.06 + bob]], INK_SOFT, 0.036);
    inkLine(ctx, [[-0.30, 0.26 + bob], [0, 0.34 + bob], [0.30, 0.26 + bob]], INK_SOFT, 0.026);

    // Branched volcanic magma sternum fissure (cold stone crack in STONE!)
    const main = [[0, -0.24 + bob], [-0.08, 0.04 + bob], [0.06, 0.28 + bob], [0, 0.52 + bob]];
    const b1 = [[-0.08, 0.04 + bob], [-0.28, -0.08 + bob]];
    const b2 = [[0.06, 0.28 + bob], [0.28, 0.14 + bob]];
    if (stone) {
      inkLine(ctx, main, '#2c333d', 0.042);
      inkLine(ctx, b1, '#2c333d', 0.028);
      inkLine(ctx, b2, '#2c333d', 0.028);
    } else {
      inkLine(ctx, main, INK, 0.085);
      inkLine(ctx, main, (windup || strike) ? mM : mS, (windup || strike) ? 0.052 : 0.034);
      inkLine(ctx, b1, (windup || strike) ? mM : mS, 0.026);
      inkLine(ctx, b2, (windup || strike) ? mM : mS, 0.026);
      if (windup || strike) {
        inkLine(ctx, main, mL, 0.022);
      }
    }

    ctx.restore();
  }
  pathFillStroke(ctx, traceTorso, null, INK, 0.058);
}

function drawStoneShieldWings(ctx, flash) {
  const [sbL, sbM, sbS] = flashRamp(flash, ...STATUE_BODY);
  const [sdL, sdM, sdS] = flashRamp(flash, ...STATUE_DARK);

  // Interlocking monolithic pale-granite winged-shield plates folded across front torso
  for (const side of [-1, 1]) {
    const tracePlate = (c) => {
      c.moveTo(side * 0.02, -0.44);
      c.lineTo(side * 0.48, -0.68);
      c.lineTo(side * 0.80, -0.18);
      c.lineTo(side * 0.72, 0.56);
      c.lineTo(side * 0.02, 0.88);
      c.closePath();
    };
    const gx0 = side < 0 ? -0.80 : 0.02;
    const gx1 = side < 0 ? -0.02 : 0.80;
    pathFillStroke(
      ctx,
      tracePlate,
      makeLinearGrad(ctx, gx0, -0.68, gx1, 0.88, side < 0 ? sbL : sdL, side < 0 ? sbM : sdM, side < 0 ? sbS : sdS),
      null, 0
    );
    if (!flash) {
      ctx.save();
      ctx.beginPath();
      tracePlate(ctx);
      ctx.clip();
      // Carved stone bevel panel & vertical seam line
      inkLine(ctx, [[side * 0.44, -0.60], [side * 0.58, 0.06], [side * 0.24, 0.66]], INK_SOFT, 0.036);
      inkLine(ctx, [[side * 0.22, -0.32], [side * 0.34, 0.26]], 'rgba(225, 232, 240, 0.35)', 0.028);
      poly(ctx, [[side * 0.02, -0.44], [side * 0.48, -0.68], [side * 0.52, -0.52], [side * 0.14, -0.28]], 'rgba(235, 240, 245, 0.26)', null, 0);
      ctx.restore();
    }
    pathFillStroke(ctx, tracePlate, null, INK, 0.056);
  }

  // Central carved stone fortress keystone clasp uniting the two wings
  shadedPoly(ctx, [[-0.14, -0.22], [0.14, -0.22], [0.18, 0.04], [0, 0.26], [-0.18, 0.04]], sbL, sdM, sdS, INK, 0.042);
}

function drawHead(ctx, stone, windup, strike, bob, flash) {
  const [bbL, bbM, bbS] = flashRamp(flash, ...(stone ? STATUE_BODY : BASALT_BODY));
  const [bdL, bdM, bdS] = flashRamp(flash, ...(stone ? STATUE_DARK : BASALT_DARK));
  const [mL, mM] = flashRamp(flash, ...MAGMA_AMBER);

  const hy = bob;

  // Outward-swept chiseled imperial stone horns
  for (const side of [-1, 1]) {
    shadedPoly(
      ctx,
      [[side * 0.20, -0.78 + hy], [side * 0.36, -1.26 + hy], [side * 0.46, -1.16 + hy], [side * 0.42, -0.66 + hy]],
      side < 0 ? bbL : bdL, bdM, bdS, INK, 0.048
    );
    if (!flash) {
      inkLine(ctx, [[side * 0.29, -0.84 + hy], [side * 0.37, -1.12 + hy]], INK_SOFT, 0.022);
    }
  }

  // Sculpted angular gargoyle cranium & tapered jaw (NO flat robot hexagon!)
  const headPts = [
    [-0.36, -0.74 + hy],
    [-0.14, -0.96 + hy],
    [0.14, -0.96 + hy],
    [0.36, -0.74 + hy],
    [0.32, -0.34 + hy],
    [0.16, -0.14 + hy],
    [0, -0.06 + hy],
    [-0.16, -0.14 + hy],
    [-0.32, -0.34 + hy],
  ];
  shadedPoly(ctx, headPts, bbL, bbM, bbS, INK, 0.056);

  if (!flash) {
    // Cool right shadow facet
    poly(ctx, [[0.04, -0.94 + hy], [0.14, -0.94 + hy], [0.34, -0.73 + hy], [0.30, -0.35 + hy], [0.14, -0.16 + hy], [0.02, -0.10 + hy]], 'rgba(12, 16, 24, 0.38)', null, 0);
    // Ridged brow crease
    inkLine(ctx, [[-0.28, -0.66 + hy], [0, -0.54 + hy], [0.28, -0.66 + hy]], INK, 0.042);

    // Deep recessed slanted ocular sockets + amber slit glow (dark hollows in STONE!)
    for (const side of [-1, 1]) {
      poly(
        ctx,
        [[side * 0.06, -0.49 + hy], [side * 0.25, -0.61 + hy], [side * 0.27, -0.46 + hy], [side * 0.08, -0.40 + hy]],
        '#0e121a', null, 0
      );
      if (!stone) {
        inkLine(
          ctx,
          [[side * 0.09, -0.47 + hy], [side * 0.23, -0.54 + hy]],
          (windup || strike) ? mL : mM,
          (windup || strike) ? 0.056 : 0.042
        );
        if (windup || strike) {
          ctx.beginPath();
          ctx.arc(side * 0.14, -0.49 + hy, 0.024, 0, Math.PI * 2);
          ctx.fillStyle = '#ffffff';
          ctx.fill();
        }
      }
    }

    // Snarling sculpted snout & tiny carved stone fangs (NOT a straight bar!)
    poly(ctx, [[-0.18, -0.26 + hy], [0, -0.22 + hy], [0.18, -0.26 + hy], [0.14, -0.17 + hy], [-0.14, -0.17 + hy]], '#0f131b', null, 0);
    if (!stone) {
      poly(ctx, [[-0.12, -0.25 + hy], [-0.08, -0.18 + hy], [-0.05, -0.25 + hy]], bbL, null, 0);
      poly(ctx, [[0.12, -0.25 + hy], [0.08, -0.18 + hy], [0.05, -0.25 + hy]], bbL, null, 0);
    }
  }
}

export function draw(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const stone = !!e.isStoneForm;
  const windup = !dead && !stone && e.combatState === 'WINDUP';
  const strike = !dead && !stone && e.combatState === 'STRIKE';

  const phase = fc * animationFrequency;
  const flap = (stone || dead) ? 0 : Math.sin(phase);
  const bob = (stone || dead) ? 0 : Math.cos(phase) * 0.06;
  const leanX = strike ? 0.12 : 0;

  beginSkin(ctx, e);
  ctx.save();
  ctx.translate(leanX, strike ? 0.04 : 0);

  // 1. Short sculpted basalt spade tail
  drawTail(ctx, stone, strike, bob, flash);

  // 2. Articulated carved-basalt wings (hidden when fused into STONE fortress buckler!)
  if (!stone) {
    drawStoneWing(ctx, -1, { windup, strike }, flap, flash);
    drawStoneWing(ctx, 1, { windup, strike }, flap, flash);
  }

  // 3. Crouched basalt hind legs & fanned stone talons
  drawLegs(ctx, stone, strike, bob, flash);

  // 4. Sculpted cathedral-basalt torso with magma sternum fissure
  drawTorso(ctx, stone, windup, strike, bob, flash);

  // 5. Forearms & clawed slash OR closed monolithic granite wing-buckler
  if (stone) {
    drawStoneShieldWings(ctx, flash);
  } else {
    drawForearms(ctx, windup, strike, bob, flash);
  }

  // 6. Fierce carved imperial gargoyle head
  drawHead(ctx, stone, windup, strike, bob, flash);

  ctx.restore();
  endSkin(ctx);
}

export function drawDying(de, t, R) {
  const ctx = getSkinCtx();
  ctx.save();
  ctx.globalAlpha = Math.max(0, 1 - t);
  ctx.translate(0, t * 5);
  ctx.scale(1 + t * 0.04, Math.max(0.25, 1 - t * 0.35));
  draw({ ...de, radius: R });
  ctx.restore();
}
