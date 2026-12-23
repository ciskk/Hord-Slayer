/**
 * love-app/tools/skins/minibosses/bloodGargoyle.mjs
 * #6 — Gárgula de Sangue (BLOOD_GARGOYLE) — MINIBOSS (Lote 2: Enxame Vampírico & Alados)
 * Neo-Arcane / Gothic Ink overhaul (v2 polished):
 * - Cathedral dark granite / basalt gargoyle evolving the vampiric wing grammar of #5 BAT
 * - Articulated stone wing-arms with thumb claws, bone phalanges tightly fitted to concave
 *   scalloped crimson-to-wine leather membranes (zero detached ribs, zero origami triangles!)
 * - Sculpted broad-shouldered demonic torso + faceted ruby heart crystal in cracked socket
 * - Fierce horned gargoyle head (sleeker heroic-monster ratio, outward-swept gothic horns,
 *   slit recessed crimson eyes, articulated jaw with 4 curved ivory fangs)
 * - Muscular bent stone arms & crouched raptor hind legs with fanned curved ivory talons
 * - Sweeping barbed stone tail separated cleanly from both hind legs
 * - All 9 combat poses truly distinct (driven directly by isStoneForm, isAirborne,
 *   actionState & enraged — fixes legacy currentSkill baker bug!)
 *
 * Envelope guardrail: baseRadius=24, MB_CELL=256, prefScale=2.4167, maxHalf=120 px (2.069 u).
 * All pixels across all 9 poses stay inside [-1.92..+1.92] x [-1.84..+1.84] so
 * scaleFactor=2.4167 stays locked uniformly across every frame.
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

const STONE_BODY = ['#6f7b90', '#3d4658', '#1a1f2a'];
const STONE_DARK = ['#4b5566', '#272e3b', '#12161f'];
const STATUE_BODY = ['#a7b1bc', '#6e7886', '#313842'];
const STATUE_DARK = ['#7d8793', '#49525e', '#1e232b'];

const MEMBRANE = ['#ee2c50', '#a91332', '#440718'];
const MEMBRANE_ENRAGED = ['#ff4264', '#be183a', '#52091c'];
const MEMBRANE_RECOVERY = ['#9e1f3a', '#5c1022', '#28060f'];
const MEMBRANE_SHADE = ['#790e25', '#420716', '#1e040b'];

const BONE = [BONE_LIGHT, BONE_MID, BONE_DARK];
const BONE_STONE = ['#919aa6', '#5c6470', '#2d333d'];

function getPalettes(opts) {
  const { stone, enraged, windup, recovery, flash } = opts;
  const body = flashRamp(flash, ...(stone ? STATUE_BODY : STONE_BODY));
  const dark = flashRamp(flash, ...(stone ? STATUE_DARK : STONE_DARK));
  const bone = flashRamp(flash, ...(stone ? BONE_STONE : BONE));

  let membSrc = MEMBRANE;
  let membShadeSrc = MEMBRANE_SHADE;
  if (stone) {
    membSrc = STATUE_DARK;
    membShadeSrc = ['#5e6774', '#39404a', '#1b1f26'];
  } else if (enraged || windup) {
    membSrc = MEMBRANE_ENRAGED;
    membShadeSrc = ['#8c112b', '#4e081a', '#24040d'];
  } else if (recovery) {
    membSrc = MEMBRANE_RECOVERY;
    membShadeSrc = ['#560e20', '#2e0712', '#17040a'];
  }
  const memb = flashRamp(flash, ...membSrc);
  const membShade = flashRamp(flash, ...membShadeSrc);

  let heart;
  if (flash) {
    heart = { light: '#ffffff', mid: '#eef6ff', dark: '#c8e5ff', vein: '#ffffff', veinCore: '#ffffff' };
  } else if (stone) {
    heart = { light: '#7b8491', mid: '#535c69', dark: '#2c323b', vein: '#20252d', veinCore: null };
  } else if (recovery) {
    heart = { light: '#b3475c', mid: '#6e192c', dark: '#2e0913', vein: '#4a1220', veinCore: null };
  } else if (enraged || windup) {
    heart = { light: '#ffe3d8', mid: '#ff284d', dark: '#75081e', vein: '#ff385c', veinCore: '#ffd8dc' };
  } else {
    heart = { light: '#ffb8c6', mid: '#e81c42', dark: '#63081c', vein: '#7a1228', veinCore: null };
  }

  let eye;
  if (flash) {
    eye = { iris: '#ffffff', core: '#ffffff' };
  } else if (stone) {
    eye = { iris: null, core: null };
  } else if (recovery) {
    eye = { iris: '#8f2c40', core: '#c47282' };
  } else if (enraged || windup) {
    eye = { iris: '#ff425e', core: '#ffe8d4' };
  } else {
    eye = { iris: '#ff294c', core: '#ffccd5' };
  }

  return { body, dark, bone, memb, membShade, heart, eye };
}

function drawWing(ctx, side, cfg, pal, opts) {
  const { stone, flash, windup, airborne, enraged, recovery } = opts;
  ctx.save();
  ctx.scale(side, 1);

  const [bL, bM, bS] = pal.body;
  const [dL, dM, dS] = pal.dark;
  const [mL, mM, mS] = pal.memb;
  const [msL, msM, msS] = pal.membShade;
  const [cL, cM, cS] = pal.bone;

  const shX = 0.36, shY = -0.34;
  const { elX, elY, tpX, tpY, f1X, f1Y, f2X, f2Y } = cfg;
  const hipX = stone ? 0.22 : 0.26;
  const hipY = stone ? 0.56 : 0.34;

  if (stone) {
    // Monolithic carved cathedral-shield wings folded snugly around torso
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(shX, shY - 0.04);
        c.lineTo(elX, elY);
        c.quadraticCurveTo(tpX + 0.07, (elY + tpY) * 0.5, tpX, tpY);
        c.lineTo(f1X, f1Y);
        c.lineTo(f2X, f2Y);
        c.lineTo(hipX, hipY);
        c.closePath();
      },
      makeLinearGrad(ctx, shX, elY, tpX, f2Y, mL, mM, mS),
      INK,
      0.06
    );

    if (!flash) {
      // Deep gothic buttress ribs & weathering cracks
      inkLine(ctx, [[elX - 0.02, elY + 0.06], [f1X - 0.04, f1Y - 0.08]], '#242932', 0.044);
      inkLine(ctx, [[elX - 0.07, elY + 0.14], [f2X + 0.04, f2Y - 0.08]], '#242932', 0.04);
      inkLine(ctx, [[elX - 0.04, elY + 0.08], [elX + 0.02, elY + 0.36], [elX - 0.06, elY + 0.62]], INK_SOFT, 0.028);
      inkLine(ctx, [[shX + 0.08, shY + 0.34], [f1X - 0.10, (shY + f1Y) * 0.5]], '#1d2229', 0.026);
      inkLine(ctx, [[shX + 0.03, shY - 0.02], [elX - 0.03, elY + 0.04]], 'rgba(224, 232, 242, 0.44)', 0.026);
    }
  } else {
    const notched = side === 1;
    const traceMembrane = (c) => {
      c.moveTo(shX, shY);
      c.quadraticCurveTo((shX + elX) * 0.5, (shY + elY) * 0.5 - 0.08, elX, elY);
      c.quadraticCurveTo((elX + tpX) * 0.5, (elY + tpY) * 0.5 - 0.08, tpX, tpY);

      if (notched) {
        const mx = (tpX + f1X) * 0.5 - 0.04;
        const my = (tpY + f1Y) * 0.5;
        c.quadraticCurveTo(tpX * 0.78 + f1X * 0.22 - 0.05, tpY * 0.56 + f1Y * 0.44, mx, my);
        c.lineTo(mx - 0.11, my - 0.04);
        c.lineTo(mx - 0.04, my + 0.09);
        c.quadraticCurveTo(f1X + 0.02, f1Y - 0.06, f1X, f1Y);
      } else {
        c.quadraticCurveTo((tpX + f1X) * 0.5 - 0.05, (tpY + f1Y) * 0.5 - 0.02, f1X, f1Y);
      }

      // Concave inner scallops
      c.quadraticCurveTo((f1X + f2X) * 0.5 - 0.04, (f1Y + f2Y) * 0.5 - 0.12, f2X, f2Y);
      c.quadraticCurveTo((f2X + hipX) * 0.5 - 0.02, (f2Y + hipY) * 0.5 - 0.14, hipX, hipY);
      c.closePath();
    };

    // 1. Curved scalloped vampiric leather membrane (cohesive with #5 BAT)
    pathFillStroke(
      ctx,
      traceMembrane,
      makeLinearGrad(ctx, shX, Math.min(elY, tpY), tpX * 0.92, f2Y, mL, mM, mS),
      INK,
      0.062
    );

    // Clip shaded fold, highlight & internal bone phalanges STRICTLY inside the membrane!
    ctx.save();
    ctx.beginPath();
    traceMembrane(ctx);
    ctx.clip();

    if (!flash) {
      // Shaded inner membrane fold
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

      // Leading crimson ridge highlight
      inkLine(
        ctx,
        [[elX + 0.05, elY + 0.06], [(elX + tpX) * 0.58, (elY + tpY) * 0.5 + 0.03]],
        enraged || windup ? 'rgba(255, 206, 214, 0.52)' : recovery ? 'rgba(210, 128, 146, 0.24)' : 'rgba(255, 166, 182, 0.36)',
        0.032
      );
    }

    // 2. Internal curved bone phalanges guaranteed inside membrane silhouette
    const drawRib = (x1, y1, x2, y2, w) => {
      ctx.beginPath();
      ctx.moveTo(x1, y1);
      ctx.lineTo(x2, y2);
      ctx.strokeStyle = flash ? '#ffffff' : INK;
      ctx.lineWidth = w + 0.038;
      ctx.stroke();
      ctx.strokeStyle = flash ? '#eef6ff' : dM;
      ctx.lineWidth = w;
      ctx.stroke();
    };
    drawRib(elX, elY + 0.03, f1X, f1Y, 0.038);
    drawRib(elX - 0.02, elY + 0.04, f2X, f2Y, 0.034);
    ctx.restore();

    // Re-stroke clean crisp outer contour over clipped ribs
    ctx.beginPath();
    traceMembrane(ctx);
    ctx.strokeStyle = INK;
    ctx.lineWidth = 0.062;
    ctx.stroke();
  }

  // 3. Sculpted granite upper wing arm (tapered, armored elbow joint)
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(shX - 0.04, shY + 0.05);
      c.quadraticCurveTo((shX + elX) * 0.5 - 0.03, (shY + elY) * 0.5 - 0.12, elX - 0.04, elY - 0.08);
      c.lineTo(elX + 0.08, elY - 0.05);
      c.quadraticCurveTo((elX + tpX) * 0.5, (elY + tpY) * 0.5 - 0.10, tpX, tpY);
      c.quadraticCurveTo((elX + tpX) * 0.5, (elY + tpY) * 0.5 - 0.01, elX + 0.03, elY + 0.06);
      c.quadraticCurveTo((shX + elX) * 0.5, (shY + elY) * 0.5 + 0.02, shX + 0.04, shY + 0.12);
      c.closePath();
    },
    makeLinearGrad(ctx, shX, Math.min(elY, tpY) - 0.08, tpX, elY + 0.10, bL, bM, bS),
    INK,
    0.05
  );

  // 4. Curved ivory/stone thumb claw perched on wing elbow
  const clawScale = airborne ? 1.08 : 1.0;
  shadedPoly(
    ctx,
    [
      [elX - 0.07 * clawScale, elY - 0.03],
      [elX + 0.05 * clawScale, elY - 0.28 * clawScale],
      [elX + 0.10 * clawScale, elY - 0.01],
    ],
    cL, cM, cS, INK, 0.038
  );

  if (!flash && !stone) {
    inkLine(ctx, [[shX + 0.06, shY - 0.04], [elX - 0.02, elY - 0.04]], 'rgba(202, 216, 238, 0.34)', 0.022);
  }

  ctx.restore();
}

function drawTail(ctx, pal, opts) {
  const { stone, flash, airborne, recovery } = opts;
  const [dL, dM, dS] = pal.dark;
  const sway = airborne ? -0.14 : recovery ? 0.12 : 0;

  // Sweeping S-curved barbed tail arcing cleanly to the lower-left clear of the hind leg
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(-0.04, 0.38);
      c.quadraticCurveTo(-0.18, 0.72 + sway * 0.3, -0.58, 0.80 + sway * 0.3);
      c.quadraticCurveTo(-0.84, 0.84 + sway * 0.4, -0.96, 0.66 + sway * 0.4);
      c.quadraticCurveTo(-0.82, 0.96 + sway * 0.4, -0.54, 0.92 + sway * 0.3);
      c.quadraticCurveTo(-0.12, 0.84 + sway * 0.3, 0.10, 0.44);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.92, 0.50, 0.06, 0.94, dL, dM, dS),
    INK,
    0.046
  );

  // Chiseled spearhead barb
  shadedPoly(
    ctx,
    [
      [-0.86, 0.72 + sway * 0.4],
      [-1.12, 0.56 + sway * 0.4],
      [-0.98, 0.84 + sway * 0.4],
      [-0.84, 0.80 + sway * 0.4],
    ],
    stone ? dL : '#626d80',
    dM,
    dS,
    INK,
    0.036
  );
  if (!flash && !stone) {
    inkLine(ctx, [[-0.90, 0.70 + sway * 0.4], [-1.06, 0.61 + sway * 0.4]], 'rgba(202, 216, 238, 0.28)', 0.018);
  }
}

function drawHindLeg(ctx, side, pose, pal, opts) {
  const { stone, flash } = opts;
  ctx.save();
  ctx.scale(side, 1);

  const [bL, bM, bS] = pal.body;
  const [dL, dM, dS] = pal.dark;
  const [cL, cM, cS] = pal.bone;

  const stretchY = pose.legY || 0;
  const spreadX = pose.legX || 0;

  // Crouched hovering predator haunch -> angled ankle (unified bent polygon)
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.14, 0.24);
      c.lineTo(0.38, 0.20);
      c.quadraticCurveTo(0.56 + spreadX * 0.4, 0.44 + stretchY * 0.4, 0.44 + spreadX, 0.68 + stretchY);
      c.lineTo(0.28 + spreadX, 0.70 + stretchY);
      c.quadraticCurveTo(0.34 + spreadX * 0.3, 0.48 + stretchY * 0.3, 0.14, 0.38);
      c.closePath();
    },
    makeLinearGrad(ctx, 0.14, 0.22, 0.52 + spreadX, 0.70 + stretchY, bL, bM, bS),
    INK,
    0.048
  );

  // Curved fanned raptor talons (organic hooked shape, zero vertical icicles!)
  const fx = 0.36 + spreadX;
  const fy = 0.69 + stretchY;

  const drawCurvedTalon = (ox, oy, cx, cy, tx, ty, w) => {
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(ox - w, oy);
        c.quadraticCurveTo(cx, cy - w * 0.6, tx, ty);
        c.quadraticCurveTo(cx - w * 0.2, cy + w * 0.9, ox + w, oy + 0.02);
        c.closePath();
      },
      makeLinearGrad(ctx, ox, oy, tx, ty, cL, cM, cS),
      INK,
      0.03
    );
  };
  drawCurvedTalon(fx - 0.07, fy, fx - 0.14, fy + 0.14, fx - 0.20, fy + 0.25, 0.042);
  drawCurvedTalon(fx + 0.02, fy + 0.01, fx + 0.04, fy + 0.18, fx + 0.01, fy + 0.31, 0.045);
  drawCurvedTalon(fx + 0.10, fy - 0.01, fx + 0.22, fy + 0.10, fx + 0.26, fy + 0.22, 0.042);

  // Sculpted ankle guard plate
  shadedPoly(
    ctx,
    [[fx - 0.10, fy - 0.08], [fx + 0.12, fy - 0.08], [fx + 0.14, fy + 0.03], [fx - 0.09, fy + 0.03]],
    dL, dM, dS, INK, 0.034
  );

  if (!flash && !stone) {
    inkLine(ctx, [[0.24, 0.30], [0.42 + spreadX * 0.4, 0.50 + stretchY * 0.4]], 'rgba(202, 216, 238, 0.30)', 0.02);
  }

  ctx.restore();
}

function drawTorso(ctx, pal, opts) {
  const { stone, flash, enraged, windup } = opts;
  const [bL, bM, bS] = pal.body;
  const [dL, dM, dS] = pal.dark;
  const h = pal.heart;

  // Heroic demonic inverted-triangle gothic torso (broad sculpted chest, tapered waist)
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0, -0.58);
      c.lineTo(0.50, -0.44);
      c.quadraticCurveTo(0.60, -0.22, 0.48, 0.04);
      c.lineTo(0.28, 0.36);
      c.lineTo(0, 0.52);
      c.lineTo(-0.28, 0.36);
      c.lineTo(-0.48, 0.04);
      c.quadraticCurveTo(-0.60, -0.22, -0.50, -0.44);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.52, -0.56, 0.48, 0.50, bL, bM, bS),
    INK,
    0.056
  );

  if (!flash) {
    // Cool right/lower shadow plane
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.06, -0.48);
        c.lineTo(0.47, -0.40);
        c.quadraticCurveTo(0.54, -0.18, 0.43, 0.04);
        c.lineTo(0.24, 0.34);
        c.lineTo(0, 0.48);
        c.lineTo(0.04, 0.14);
        c.closePath();
      },
      'rgba(10, 14, 24, 0.34)',
      null,
      0
    );

    // Chiseled pectoral bevels & gothic rib seams
    inkLine(ctx, [[-0.44, -0.38], [-0.14, -0.48]], 'rgba(216, 228, 246, 0.40)', 0.024);
    inkLine(ctx, [[-0.38, -0.14], [-0.18, 0.08], [-0.22, 0.28]], INK_SOFT, 0.024);
    inkLine(ctx, [[0.38, -0.14], [0.18, 0.08], [0.22, 0.28]], INK_SOFT, 0.024);
    inkLine(ctx, [[-0.18, 0.25], [0, 0.32], [0.18, 0.25]], INK_SOFT, 0.022);

    // Stone fractures radiating from the heart socket (glow crimson during WINDUP / ENRAGED!)
    const drawCrack = (pts) => {
      if (h.veinCore) {
        inkLine(ctx, pts, h.vein, 0.054);
        inkLine(ctx, pts, h.veinCore, 0.018);
      } else {
        inkLine(ctx, pts, stone ? '#20252d' : h.vein, stone ? 0.036 : 0.026);
      }
    };
    drawCrack([[-0.12, -0.22], [-0.30, -0.32], [-0.44, -0.20]]);
    drawCrack([[0.12, -0.22], [0.30, -0.30], [0.42, -0.16]]);
    drawCrack([[-0.08, 0.09], [-0.22, 0.18]]);
    drawCrack([[0.08, 0.09], [0.22, 0.18]]);
    if (stone) {
      drawCrack([[-0.22, -0.44], [-0.12, -0.24]]);
      drawCrack([[0.04, 0.14], [0.02, 0.46]]);
    }
  }

  // Cracked gothic stone bezel framing the heart crystal
  shadedPoly(
    ctx,
    [[0, -0.34], [0.25, -0.12], [0.20, 0.08], [0, 0.28], [-0.20, 0.08], [-0.25, -0.12]],
    dL, dM, dS, INK, 0.044
  );

  // Multifaceted ruby blood-heart crystal (calcified stone gem in STONE form)
  const heartPulse = enraged || windup ? 1.12 : 1.0;
  ctx.save();
  ctx.translate(0, -0.05);
  ctx.scale(heartPulse, heartPulse);
  poly(
    ctx,
    [[0, -0.22], [0.16, -0.05], [0, 0.24], [-0.16, -0.05]],
    h.mid,
    INK,
    0.042
  );
  if (!flash) {
    poly(ctx, [[0, -0.20], [0, -0.02], [-0.14, -0.05]], h.light, null, 0);
    poly(ctx, [[0, -0.02], [0.14, -0.05], [0, 0.21]], h.dark, null, 0);
    if (!stone) {
      poly(ctx, [[-0.04, -0.13], [0.02, -0.08], [-0.02, -0.02], [-0.07, -0.07]], h.veinCore || '#ffe2e8', null, 0);
    }
  }
  ctx.restore();

  // Sharp gothic pointed pelvis keystone (replaces flat robot belt!)
  shadedPoly(
    ctx,
    [[-0.24, 0.30], [0, 0.36], [0.24, 0.30], [0.14, 0.48], [0, 0.60], [-0.14, 0.48]],
    dL, dM, dS, INK, 0.038
  );
}

function drawArm(ctx, side, shX, shY, elX, elY, hx, hy, clawSpread, pal, opts) {
  const { stone, flash, enraged } = opts;
  ctx.save();
  ctx.scale(side, 1);

  const [bL, bM, bS] = pal.body;
  const [dL, dM, dS] = pal.dark;
  const [cL, cM, cS] = pal.bone;

  // Muscular bent stone arm (sculpted shoulder -> bicep -> tapered forearm)
  const midX = (shX + elX) * 0.5;
  const midY = (shY + elY) * 0.5;
  const fMidX = (elX + hx) * 0.5;
  const fMidY = (elY + hy) * 0.5;
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(shX - 0.12, shY - 0.08);
      c.quadraticCurveTo(shX + 0.14, shY - 0.24, shX + 0.24, shY - 0.02);
      c.quadraticCurveTo(midX + 0.20, midY, elX + 0.16, elY + 0.02);
      c.quadraticCurveTo(fMidX + 0.14, fMidY, hx + 0.10, hy - 0.04);
      c.lineTo(hx - 0.10, hy + 0.06);
      c.quadraticCurveTo(fMidX - 0.12, fMidY + 0.08, elX - 0.11, elY + 0.12);
      c.quadraticCurveTo(midX - 0.12, midY + 0.10, shX - 0.12, shY + 0.12);
      c.closePath();
    },
    makeLinearGrad(ctx, shX - 0.14, shY - 0.20, hx + 0.12, hy + 0.10, bL, bM, bS),
    INK,
    0.048
  );

  // Subtle carved granite shoulder pauldron cap
  shadedPoly(
    ctx,
    [
      [shX - 0.12, shY - 0.10],
      [shX + 0.08, shY - 0.24],
      [shX + 0.28, shY - 0.10],
      [shX + 0.20, shY + 0.04],
      [shX - 0.06, shY + 0.02],
    ],
    bL, bM, dS, INK, 0.04
  );

  // Bracer cuff + 3 curved fanned predatory claws
  const ang = Math.atan2(hy - elY, hx - elX);
  ctx.save();
  ctx.translate(hx, hy);
  ctx.rotate(ang);
  shadedPoly(
    ctx,
    [[-0.14, -0.09], [0.02, -0.10], [0.04, 0.10], [-0.14, 0.09]],
    dL, dM, dS, INK, 0.032
  );

  const sp = clawSpread || 1.0;
  const drawClaw = (by, cpx, cpy, tx, ty, w) => {
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.0, by - w);
        c.quadraticCurveTo(cpx * sp, cpy * sp - w * 0.6, tx * sp, ty * sp);
        c.quadraticCurveTo(cpx * sp - 0.02, cpy * sp + w * 0.8, 0.01, by + w);
        c.closePath();
      },
      makeLinearGrad(ctx, 0, by, tx * sp, ty * sp, cL, cM, cS),
      INK,
      0.028
    );
  };
  drawClaw(-0.07, 0.17, -0.20, 0.30, -0.24, 0.04);
  drawClaw(0.0,   0.20, -0.04, 0.36, 0.04,  0.044);
  drawClaw(0.07,  0.16,  0.14, 0.28, 0.24,  0.04);
  ctx.restore();

  if (!flash && !stone) {
    if (enraged && pal.heart.veinCore) {
      inkLine(ctx, [[shX + 0.02, shY - 0.02], [elX + 0.02, elY + 0.02]], pal.heart.vein, 0.044);
      inkLine(ctx, [[shX + 0.02, shY - 0.02], [elX + 0.02, elY + 0.02]], pal.heart.veinCore, 0.015);
    }
    inkLine(ctx, [[shX - 0.02, shY - 0.14], [shX + 0.18, shY - 0.10]], 'rgba(214, 226, 244, 0.34)', 0.02);
  }

  ctx.restore();
}

function drawHead(ctx, hy, headRot, jawOpen, pal, opts) {
  const { stone, flash } = opts;
  const [bL, bM, bS] = pal.body;
  const [dL, dM, dS] = pal.dark;
  const [cL, cM, cS] = pal.bone;

  ctx.save();
  ctx.translate(0, hy);
  ctx.rotate(headRot);
  // Slightly sleeker demonic scale nestled into thick stone neck -> heroic miniboss silhouette!
  ctx.scale(0.90, 0.90);

  // 1. Outward-swept gothic horns & sharp stone ears
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    shadedPoly(
      ctx,
      [[0.26, -0.14], [0.58, -0.30], [0.46, -0.06], [0.30, 0.04]],
      dL, dM, dS, INK, 0.044
    );
    pathFillStroke(
      ctx,
      (c) => {
        c.moveTo(0.14, -0.34);
        c.quadraticCurveTo(0.32, -0.68, 0.62, -0.78);
        c.quadraticCurveTo(0.46, -0.52, 0.34, -0.26);
        c.closePath();
      },
      makeLinearGrad(ctx, 0.14, -0.78, 0.60, -0.26, cL, dM, dS),
      INK,
      0.048
    );
    if (!flash) {
      inkLine(ctx, [[0.24, -0.44], [0.38, -0.50]], INK_SOFT, 0.022);
      inkLine(ctx, [[0.34, -0.56], [0.48, -0.62]], INK_SOFT, 0.02);
    }
    ctx.restore();
  }

  // 2. Dark mouth interior + lower jaw
  const drop = stone ? 0 : jawOpen * 0.14;
  if (!flash && !stone) {
    poly(
      ctx,
      [[-0.22, -0.02], [0.22, -0.02], [0.16, 0.13 + drop], [0, 0.17 + drop], [-0.16, 0.13 + drop]],
      '#14050b',
      INK,
      0.032
    );
  }
  shadedPoly(
    ctx,
    [[-0.22, 0.06 + drop * 0.8], [0.22, 0.06 + drop * 0.8], [0.14, 0.22 + drop], [0, 0.25 + drop], [-0.14, 0.22 + drop]],
    dL, dM, dS, INK, 0.042
  );

  // 4 sharp ivory vampire fangs
  if (!stone) {
    for (const side of [-1, 1]) {
      shadedPoly(
        ctx,
        [[side * 0.07, -0.01], [side * 0.17, -0.01], [side * 0.12, 0.16 + drop * 0.4]],
        cL, cM, cS, INK, 0.026
      );
      if (drop > 0.02) {
        shadedPoly(
          ctx,
          [[side * 0.05, 0.10 + drop * 0.8], [side * 0.12, 0.10 + drop * 0.8], [side * 0.08, 0.02 + drop * 0.65]],
          cL, cM, cS, INK, 0.022
        );
      }
    }
  } else {
    inkLine(ctx, [[-0.14, 0.06], [0, 0.08], [0.14, 0.06]], '#1c2026', 0.034);
  }

  // 3. Faceted demonic gargoyle skull
  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0, -0.44);
      c.lineTo(0.28, -0.36);
      c.lineTo(0.39, -0.14);
      c.lineTo(0.26, 0.04);
      c.lineTo(0, -0.02);
      c.lineTo(-0.26, 0.04);
      c.lineTo(-0.39, -0.14);
      c.lineTo(-0.28, -0.36);
      c.closePath();
    },
    makeLinearGrad(ctx, -0.34, -0.44, 0.34, 0.04, bL, bM, bS),
    INK,
    0.054
  );

  if (!flash) {
    poly(ctx, [[-0.28, -0.26], [0, -0.14], [0.28, -0.26], [0.18, -0.34], [0, -0.26], [-0.18, -0.34]], dS, null, 0);
    poly(ctx, [[-0.06, -0.16], [0, -0.03], [0.06, -0.16], [0, -0.24]], dL, INK, 0.026);
    inkLine(ctx, [[-0.22, -0.35], [-0.04, -0.39]], 'rgba(214, 226, 244, 0.36)', 0.022);
    if (stone) {
      inkLine(ctx, [[-0.14, -0.40], [-0.08, -0.22], [-0.15, -0.04]], '#1e232a', 0.034);
    }
  }

  // 4. Slanted recessed eye sockets with contained crimson slit eyes
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    poly(ctx, [[0.06, -0.18], [0.27, -0.27], [0.25, -0.13], [0.08, -0.09]], '#0f121a', null, 0);
    if (pal.eye.iris) {
      poly(ctx, [[0.09, -0.16], [0.24, -0.22], [0.22, -0.15], [0.10, -0.12]], pal.eye.iris, null, 0);
      if (pal.eye.core) {
        poly(ctx, [[0.13, -0.16], [0.19, -0.19], [0.18, -0.15]], pal.eye.core, null, 0);
      }
    }
    ctx.restore();
  }

  ctx.restore();
}

function drawStrikeSlash(ctx, enraged, flash) {
  const outerCol = flash ? '#ffffff' : enraged ? '#ff294e' : '#e01e44';
  const innerCol = flash ? '#ffffff' : enraged ? '#ffe9be' : '#ffd1dc';
  const span = enraged ? 1.03 : 0.96;

  ctx.save();
  // Anchored tighter around the slashing right claw & angled diagonally for kinetic force!
  ctx.translate(0.10, 0.02);
  ctx.rotate(0.12);
  ctx.scale(span, span);

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.76, -0.92);
      c.quadraticCurveTo(1.62, -0.06, 0.90, 0.78);
      c.quadraticCurveTo(1.30, -0.06, 0.68, -0.74);
      c.closePath();
    },
    outerCol,
    INK,
    0.044
  );

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.84, -0.72);
      c.quadraticCurveTo(1.44, -0.06, 0.94, 0.56);
      c.quadraticCurveTo(1.20, -0.06, 0.80, -0.58);
      c.closePath();
    },
    innerCol,
    null,
    0
  );

  pathFillStroke(
    ctx,
    (c) => {
      c.moveTo(0.62, -0.50);
      c.quadraticCurveTo(1.20, 0.14, 0.76, 0.70);
      c.quadraticCurveTo(1.02, 0.12, 0.58, -0.42);
      c.closePath();
    },
    outerCol,
    INK,
    0.028
  );

  if (enraged && !flash) {
    poly(ctx, [[1.38, -0.52], [1.58, -0.60], [1.46, -0.42]], '#ffe6b8', INK, 0.024);
    poly(ctx, [[1.32, 0.48], [1.54, 0.56], [1.40, 0.36]], '#ff3d60', INK, 0.024);
  }

  ctx.restore();
}

function drawParts(e) {
  const ctx = getSkinCtx();
  const fc = getSkinFrameCount();
  const flash = isFlash(e);
  const dead = e.deathPose !== undefined;
  const stone = !!e.isStoneForm;
  const airborne = !dead && !stone && !!(e.isAirborne || (e.elevZ || 0) > 0);
  const action = dead ? 'DEAD' : stone ? 'STONE' : airborne ? 'AIRBORNE' : (e.actionState || 'CHASE');
  const enraged = !dead && !stone && !!e.enraged;
  const windup = action === 'WINDUP';
  const strike = action === 'STRIKE';
  const recovery = action === 'RECOVERY';

  const opts = { stone, enraged, windup, recovery, airborne, flash };
  const pal = getPalettes(opts);

  const phase = dead || stone ? 0 : fc * 0.15;
  const s = Math.sin(phase);
  const tipLag = Math.sin(phase - 0.55);

  let wingL, wingR;
  let bob = 0;
  let rot = 0;
  let scale = 1.0;
  let headY = -0.72;
  let headRot = 0;
  let jawOpen = 0.25 + Math.max(0, s) * 0.22;
  let legPose = { legX: 0, legY: 0 };
  let arms;

  if (stone) {
    wingL = { elX: 0.64, elY: -0.94, tpX: 0.84, tpY: -0.60, f1X: 0.78, f1Y: 0.36, f2X: 0.54, f2Y: 0.68 };
    wingR = wingL;
    bob = 0.04;
    headY = -0.62;
    jawOpen = 0;
    legPose = { legX: -0.04, legY: 0.02 };
    arms = {
      l: [0.40, -0.32, 0.48, 0.04, 0.22, 0.18, 0.82],
      r: [0.40, -0.32, 0.48, 0.04, 0.22, 0.18, 0.82],
    };
  } else if (airborne) {
    wingL = {
      elX: 1.04, elY: -1.04 + s * 0.06,
      tpX: 1.90, tpY: -1.26 + tipLag * 0.08,
      f1X: 1.62, f1Y: -0.24 + tipLag * 0.06,
      f2X: 1.02, f2Y: 0.34 + s * 0.04,
    };
    wingR = wingL;
    bob = -0.10;
    rot = 0.06;
    headY = -0.68;
    headRot = 0.08;
    jawOpen = 0.90;
    legPose = { legX: 0.14, legY: 0.16 };
    arms = {
      l: [0.42, -0.32, 0.78, -0.04, 0.88, 0.36, 1.22],
      r: [0.42, -0.32, 0.78, -0.04, 0.88, 0.36, 1.22],
    };
  } else if (windup) {
    wingL = { elX: 0.78, elY: -1.14, tpX: 1.28, tpY: -1.42, f1X: 1.08, f1Y: -0.26, f2X: 0.76, f2Y: 0.26 };
    wingR = wingL;
    bob = -0.06;
    rot = -0.08;
    headY = -0.76;
    headRot = -0.08;
    jawOpen = 1.0;
    legPose = { legX: 0.04, legY: 0.02 };
    arms = {
      l: [0.42, -0.36, 0.70, -0.58, 0.86, -0.32, 1.16],
      r: [0.42, -0.36, 0.70, -0.58, 0.86, -0.32, 1.16],
    };
  } else if (strike) {
    wingL = { elX: 0.96, elY: -0.92, tpX: 1.62, tpY: -1.18, f1X: 1.38, f1Y: -0.10, f2X: 0.90, f2Y: 0.40 };
    wingR = { elX: 0.80, elY: -0.66, tpX: 1.30, tpY: -0.82, f1X: 1.08, f1Y: 0.04, f2X: 0.72, f2Y: 0.42 };
    bob = 0.02;
    rot = enraged ? 0.14 : 0.11;
    scale = enraged ? 1.03 : 1.0;
    headY = -0.68;
    headRot = 0.12;
    jawOpen = 0.94;
    legPose = { legX: 0.06, legY: 0.04 };
    arms = {
      l: [0.42, -0.28, 0.68, -0.02, 0.58, 0.28, 1.05],
      r: [0.44, -0.30, 0.80, -0.18, 1.06, 0.0, 1.24],
    };
  } else if (recovery) {
    wingL = { elX: 0.74, elY: -0.38, tpX: 1.16, tpY: -0.14, f1X: 0.98, f1Y: 0.48, f2X: 0.64, f2Y: 0.62 };
    wingR = wingL;
    bob = 0.14;
    rot = 0.06;
    headY = -0.58;
    headRot = 0.18;
    jawOpen = 0.15;
    legPose = { legX: -0.04, legY: 0.0 };
    arms = {
      l: [0.40, -0.22, 0.52, 0.22, 0.44, 0.52, 0.86],
      r: [0.40, -0.22, 0.52, 0.22, 0.44, 0.52, 0.86],
    };
  } else {
    const elOff = s * 0.22;
    const tipOff = tipLag * 0.34;
    const spread = enraged ? 1.07 : 1.0;
    wingL = {
      elX: 0.92 * spread, elY: -0.82 + elOff,
      tpX: (1.66 - Math.max(0, -s) * 0.10) * spread, tpY: -0.96 + tipOff,
      f1X: 1.38 * spread, f1Y: -0.06 + tipOff * 0.55,
      f2X: 0.88 * spread, f2Y: 0.42 + elOff * 0.35,
    };
    wingR = wingL;
    bob = dead ? 0 : -s * 0.06;
    scale = enraged ? 1.04 : 1.0;
    headY = enraged ? -0.74 : -0.70;
    headRot = enraged ? -0.04 : s * 0.03;
    jawOpen = enraged ? 0.88 : 0.28 + Math.max(0, s) * 0.20;
    legPose = { legX: enraged ? 0.04 : 0, legY: -s * 0.03 };
    arms = {
      l: [0.42, -0.32, 0.70, 0.0 + elOff * 0.18, 0.62, 0.32 + tipOff * 0.14, enraged ? 1.12 : 1.0],
      r: [0.42, -0.32, 0.70, 0.0 + elOff * 0.18, 0.62, 0.32 + tipOff * 0.14, enraged ? 1.12 : 1.0],
    };
  }

  beginSkin(ctx, e);
  ctx.translate(0, bob);
  if (scale !== 1.0) ctx.scale(scale, scale);
  if (rot !== 0) ctx.rotate(rot);

  drawTail(ctx, pal, opts);
  drawWing(ctx, -1, wingL, pal, opts);
  drawWing(ctx, 1, wingR, pal, opts);
  drawHindLeg(ctx, -1, legPose, pal, opts);
  drawHindLeg(ctx, 1, legPose, pal, opts);
  drawTorso(ctx, pal, opts);
  drawArm(ctx, -1, ...arms.l, pal, opts);
  drawArm(ctx, 1, ...arms.r, pal, opts);
  drawHead(ctx, headY, headRot, jawOpen, pal, opts);
  if (strike) {
    drawStrikeSlash(ctx, enraged, flash);
  }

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
