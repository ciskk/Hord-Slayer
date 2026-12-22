/**
 * love-app/tools/skins/skinContext.mjs
 * Standalone rendering context and animation frame store for custom Hord Slayer skins.
 * Zero dependencies on the legacy HTML5 /src/ directory.
 */

let currentCtx = null;
let currentFrameCount = 0;

export function setSkinCtx(ctx) {
  currentCtx = ctx;
}

export function getSkinCtx() {
  return currentCtx;
}

export function setSkinFrameCount(fc) {
  currentFrameCount = Number.isFinite(fc) ? fc : 0;
}

export function getSkinFrameCount() {
  return currentFrameCount;
}

/**
 * Normalizes a world-space aim angle relative to the entity's horizontal facing
 * into the range [-PI, PI].
 */
export function getRelativeAimAngle(angle, facing = 1) {
  const base = facing === -1 ? Math.PI : 0;
  let diff = (Number.isFinite(angle) ? angle : base) - base;
  while (diff > Math.PI) diff -= Math.PI * 2;
  while (diff < -Math.PI) diff += Math.PI * 2;
  return diff;
}
