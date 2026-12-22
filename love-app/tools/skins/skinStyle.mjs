/**
 * love-app/tools/skins/skinStyle.mjs
 * Shared Neo-Arcane / Gothic Ink Canvas 2D drawing primitives for love-app creature skins.
 * Aligned with love-app/src/render/heroes/, bosses/, and structureRenderer.lua:
 * - Crisp dark ink contour (#0c101a), balanced stroke weight (no thick sticker lines)
 * - Consistent top-left lighting with cool/dark shadow planes
 * - Contained emissive accents (zero blurry AI-slop radial halos)
 * - Clean hit-flash support when called dynamically
 */

export const INK = '#0c101a';
export const INK_SOFT = 'rgba(12, 16, 26, 0.55)';
export const BONE_LIGHT = '#e3dfd0';
export const BONE_MID = '#c4bda8';
export const BONE_DARK = '#7b7566';

export function isFlash(e) {
  return !!(e && e.hitFlash > 0);
}

export function beginSkin(ctx, e) {
  ctx.save();
  const radius = Number.isFinite(e?.radius) && e.radius > 0 ? e.radius : 12;
  ctx.scale(radius, radius);
  ctx.lineJoin = 'round';
  ctx.lineCap = 'round';
  ctx.miterLimit = 3;
}

export function endSkin(ctx) {
  ctx.restore();
}

export function tracePoly(ctx, pts) {
  ctx.beginPath();
  ctx.moveTo(pts[0][0], pts[0][1]);
  for (let i = 1; i < pts.length; i++) {
    ctx.lineTo(pts[i][0], pts[i][1]);
  }
  ctx.closePath();
}

export function poly(ctx, pts, fill, outline = INK, width = 0.052) {
  tracePoly(ctx, pts);
  if (fill) {
    ctx.fillStyle = fill;
    ctx.fill();
  }
  if (outline && width > 0) {
    ctx.strokeStyle = outline;
    ctx.lineWidth = width;
    ctx.stroke();
  }
}

export function makeLinearGrad(ctx, x0, y0, x1, y1, lightCol, midCol, shadeCol) {
  const g = ctx.createLinearGradient(x0, y0, x1, y1);
  g.addColorStop(0, lightCol);
  g.addColorStop(0.52, midCol);
  g.addColorStop(1, shadeCol);
  return g;
}

/**
 * Draws a filled polygon with a top-left -> bottom-right linear gradient
 * computed from its bounding box (or custom gradDir = [x0, y0, x1, y1]),
 * then strokes a crisp Gothic ink outline.
 */
export function shadedPoly(ctx, pts, lightCol, midCol, shadeCol, outline = INK, width = 0.052, gradDir = null) {
  let x0, y0, x1, y1;
  if (gradDir) {
    [x0, y0, x1, y1] = gradDir;
  } else {
    let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
    for (let i = 0; i < pts.length; i++) {
      const px = pts[i][0];
      const py = pts[i][1];
      if (px < minX) minX = px;
      if (py < minY) minY = py;
      if (px > maxX) maxX = px;
      if (py > maxY) maxY = py;
    }
    x0 = minX;
    y0 = minY;
    x1 = maxX;
    y1 = maxY;
  }
  const fill = makeLinearGrad(ctx, x0, y0, x1, y1, lightCol, midCol, shadeCol);
  poly(ctx, pts, fill, outline, width);
}

/**
 * Draws an arbitrary curved path using traceFn(ctx), fills it, and strokes an ink contour.
 */
export function pathFillStroke(ctx, traceFn, fill, outline = INK, width = 0.052) {
  ctx.beginPath();
  traceFn(ctx);
  if (fill) {
    ctx.fillStyle = fill;
    ctx.fill();
  }
  if (outline && width > 0) {
    ctx.strokeStyle = outline;
    ctx.lineWidth = width;
    ctx.stroke();
  }
}

/**
 * Draws a tapered anatomical limb capsule between (x1, y1) and (x2, y2) with radii r1 -> r2,
 * top-left lit gradient fill, and crisp dark ink outline.
 */
export function taperedLimb(ctx, x1, y1, x2, y2, r1, r2, lightCol, midCol, shadeCol, outline = INK, width = 0.048) {
  const dx = x2 - x1;
  const dy = y2 - y1;
  const len = Math.hypot(dx, dy) || 0.001;
  const ang = Math.atan2(dy, dx);
  const nx = -Math.sin(ang);
  const ny = Math.cos(ang);

  const trace = (c) => {
    c.moveTo(x1 + nx * r1, y1 + ny * r1);
    c.lineTo(x2 + nx * r2, y2 + ny * r2);
    c.arc(x2, y2, r2, ang + Math.PI * 0.5, ang - Math.PI * 0.5, true);
    c.lineTo(x1 - nx * r1, y1 - ny * r1);
    c.arc(x1, y1, r1, ang - Math.PI * 0.5, ang + Math.PI * 0.5, true);
    c.closePath();
  };

  const span = Math.max(r1, r2);
  const gx0 = (x1 + x2) * 0.5 - nx * span - (dx / len) * span * 0.4;
  const gy0 = (y1 + y2) * 0.5 - ny * span - (dy / len) * span * 0.4;
  const gx1 = (x1 + x2) * 0.5 + nx * span + (dx / len) * span * 0.4;
  const gy1 = (y1 + y2) * 0.5 + ny * span + (dy / len) * span * 0.4;

  const fill = makeLinearGrad(ctx, gx0, gy0, gx1, gy1, lightCol, midCol, shadeCol);
  pathFillStroke(ctx, trace, fill, outline, width);
}

/**
 * Fine interior line for fabric folds, seams, stitches, cracks, or bone striations.
 */
export function inkLine(ctx, pts, color = INK_SOFT, width = 0.026) {
  if (!pts || pts.length < 2) return;
  ctx.beginPath();
  ctx.moveTo(pts[0][0], pts[0][1]);
  for (let i = 1; i < pts.length; i++) {
    ctx.lineTo(pts[i][0], pts[i][1]);
  }
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.stroke();
}

/**
 * Sculpted dark recessed eye socket with contained crisp ember iris and tiny hot core.
 * Deliberately avoids blurry radial halos.
 */
export function eyeSocketEmber(ctx, x, y, rx, ry, angle = 0, irisCol = '#e03446', coreCol = '#ffc2b0') {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);

  // Dark recessed socket
  ctx.beginPath();
  ctx.ellipse(0, 0, rx * 1.45, ry * 1.4, 0, 0, Math.PI * 2);
  ctx.fillStyle = '#101520';
  ctx.fill();

  // Contained crisp iris
  ctx.beginPath();
  ctx.ellipse(rx * 0.14, 0, rx * 0.86, ry * 0.8, 0, 0, Math.PI * 2);
  ctx.fillStyle = irisCol;
  ctx.fill();

  // Tiny hot core glint
  ctx.beginPath();
  ctx.ellipse(rx * 0.24, -ry * 0.18, Math.max(0.015, rx * 0.34), Math.max(0.012, ry * 0.32), 0, 0, Math.PI * 2);
  ctx.fillStyle = coreCol;
  ctx.fill();

  ctx.restore();
}

/**
 * Small inked metal rivet with a crisp top-left specular dot.
 */
export function metalRivet(ctx, x, y, r = 0.036, lightCol = '#c8d2de') {
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fillStyle = '#252b36';
  ctx.fill();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 0.02;
  ctx.stroke();

  ctx.beginPath();
  ctx.arc(x - r * 0.28, y - r * 0.28, Math.max(0.008, r * 0.36), 0, Math.PI * 2);
  ctx.fillStyle = lightCol;
  ctx.fill();
}

/**
 * Helper to resolve a 3-tone ramp respecting hitFlash.
 */
export function flashRamp(flash, lightCol, midCol, shadeCol) {
  if (!flash) return [lightCol, midCol, shadeCol];
  return ['#ffffff', '#eef6ff', '#c8e5ff'];
}
