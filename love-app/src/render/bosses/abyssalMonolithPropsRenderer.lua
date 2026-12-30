-- Boss 2: Ignis Lithos, o Monólito Abissal — Props Renderer (Basalt Pillars, Pending Pillars, Pillar Remains & Thermal Vents)
-- Zero-GC, strictly convex primitives, zero love.math.triangulate calls.
-- Phase 2: Reliquary Seraphic basalt pillars redesign (seed variation, cubic ease-out eruption,
-- 4 rubble slabs, 3-plane obelisk + stepped capitel, progressive HP cracks, clean base HP bar,
-- 2.5D elliptical resonance, detailed pillar remains, silhouette shadow sync).

local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local mats = require("src.render.bosses.abyssalMonolithMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local floor = math.floor
local PI = math.pi
local TAU = PI * 2

local SHARED = mats.SHARED
local clamp01 = mats.clamp01
local setRad = mats.setRad
local selectPalette = mats.selectPalette
local drawGoldPyramidStud = mats.drawGoldPyramidStud
local drawCircuitPolyline = mats.drawCircuitPolyline
local tracePolyN = mats.tracePolyN

-- Zero-GC disjoint dashed circle/ellipse strokes (avoids vg.setLineDash table alloc)
local function strokeDashedEllipse(cx, cy, rx, ry, dashCount, duty, phase)
  local step = TAU / dashCount
  local span = step * duty
  local off = phase or 0
  vg.beginPath()
  for i = 0, dashCount - 1 do
    local a0 = off + i * step
    local am = a0 + span * 0.5
    local a1 = a0 + span
    vg.moveTo(cx + cos(a0) * rx, cy + sin(a0) * ry)
    vg.lineTo(cx + cos(am) * rx, cy + sin(am) * ry)
    vg.lineTo(cx + cos(a1) * rx, cy + sin(a1) * ry)
  end
  vg.stroke()
end

local function strokeEllipticalArc(cx, cy, rx, ry, a0, sweep, segs)
  local n = max(2, segs)
  vg.beginPath()
  vg.moveTo(cx + cos(a0) * rx, cy + sin(a0) * ry)
  for i = 1, n do
    local a = a0 + sweep * (i / n)
    vg.lineTo(cx + cos(a) * rx, cy + sin(a) * ry)
  end
  vg.stroke()
end

-- Deterministic base rubble slabs positioned above HP bar (py + 22)
local PILLAR_RUBBLE_OFFS = {
  { dx = -24, dy =  5.0, w = 10.5, h = 5.2, r = -0.34, tone = 1 },
  { dx =  24, dy =  6.0, w = 11.0, h = 5.4, r =  0.30, tone = 2 },
  { dx = -16, dy = 12.6, w =  8.2, h = 4.0, r =  0.18, tone = 2 },
  { dx =  16, dy = 11.8, w =  8.6, h = 4.2, r = -0.22, tone = 1 },
}

-- Pre-allocated strictly convex scratch polygons (zero per-frame alloc)
local POLY_COL_L = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_COL_R = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_FACET = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_SHD_R = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_SKIRT_L = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_SKIRT_R = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_CAP_TOP = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_CHIP = { 0, 0, 0, 0, 0, 0, 0, 0 }
local RUBBLE_QUAD = { 0, 0, 0, 0, 0, 0, 0, 0 }
local CIRC_PIL_L = { 0, 0, 0, 0, 0, 0, 0, 0 }
local CIRC_PIL_R = { 0, 0, 0, 0, 0, 0, 0, 0 }
local REM_L = { 0, 0, 0, 0, 0, 0, 0, 0 }
local REM_R = { 0, 0, 0, 0, 0, 0, 0, 0 }
local REM_SHARD = { 0, 0, 0, 0, 0, 0, 0, 0 }
local SIL_QUAD = { 0, 0, 0, 0, 0, 0, 0, 0 }
local SIL_CAP = { 0, 0, 0, 0, 0, 0, 0, 0 }

-- Deterministic pillar shape metrics shared across draw & shadow projection
local function computePillarMetrics(pil)
  local r = pil.radius or 28
  local seed = pil.seed or 0
  local hFull = 58 + (sin(seed * 2.1) * 0.5 + 0.5) * 12
  local lean = sin(seed * 1.37) * 3.8
  local baseW = r * 0.92
  local topW = r * (0.58 + cos(seed * 0.9) * 0.05)
  local eruptP
  if pil.eruptTimer ~= nil and pil.eruptMaxTimer ~= nil then
    eruptP = clamp01(1 - pil.eruptTimer / max(1, pil.eruptMaxTimer))
  else
    eruptP = clamp01(pil.riseProg or 1.0)
  end
  local rise = (eruptP < 1) and (1 - (1 - eruptP) * (1 - eruptP) * (1 - eruptP)) or 1.0
  local lifeLeft = pil.life or 720
  local fade = (lifeLeft < 90) and clamp01(lifeLeft / 90) or 1.0
  return r, seed, hFull, lean, baseW, topW, rise, lifeLeft, fade
end

-- ============================================================================
-- 1. Pending Pillars (WINDUP_PILLARS ground telegraphs, 2.5D elliptical)
-- ============================================================================
function M.drawPendingPillars(boss, fc, isEnraged, isP3, mobAlpha)
  if not boss or boss.actionState ~= "WINDUP_PILLARS" then return end
  local pending = boss.pendingPillars
  if not pending or #pending == 0 then return end
  local aMul = mobAlpha or 1.0
  if aMul <= 0.005 then return end

  local pal = selectPalette(false, isEnraged, isP3)
  local maxT = max(1, boss.maxActionTimer or 42)
  local prog = clamp01(1 - ((boss.actionTimer or 0) / maxT))
  local detail = not graphicsQuality.isPerformance()
  local rx, ry = 34, 22
  local pulse = 0.72 + 0.28 * sin((fc or 0) * 0.28)

  vg.push()
  vg.mulAlpha(aMul)
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  for i = 1, #pending do
    local pt = pending[i]
    local px, py = pt.x or 0, pt.y or 0
    local hotCol = (prog > 0.78) and "#fff3cc" or (isP3 and "#ff5e3a" or "#f39c12")

    -- 2.5D dark fracture bed & rising magma fill
    vg.setFillColor("#15111c", 0.52)
    vg.fillEllipse(px, py + 2, rx, ry, 0, detail and 24 or 16)
    vg.setFillColor(isP3 and "#ff3824" or "#e86418", (0.16 + prog * 0.30) * pulse)
    vg.fillEllipse(px, py + 2, max(4, rx * prog), max(3, ry * prog), 0, detail and 22 or 14)

    -- Dashed 2.5D border with dark ink bed
    vg.setStrokeColor("#0c0912", 0.78)
    vg.setLineWidth(3.6)
    strokeDashedEllipse(px, py + 2, rx, ry, 16, 0.58, 0)
    vg.setStrokeColor(hotCol, 0.92)
    vg.setLineWidth(1.9)
    strokeDashedEllipse(px, py + 2, rx, ry, 16, 0.58, 0)

    -- 4 radial basalt cracks expanding with prog
    local cLen = 10 + 22 * prog
    vg.beginPath()
    for ci = 0, 3 do
      local ang = 0.42 + ci * (PI * 0.5) + (i * 0.37)
      local ca, sa = cos(ang), sin(ang)
      local jx = px + ca * (cLen * 0.55) - sa * 3.0
      local jy = py + 2 + sa * (cLen * 0.55) * 0.64 + ca * 2.0
      local ex = px + ca * cLen
      local ey = py + 2 + sa * cLen * 0.64
      vg.moveTo(px, py + 2)
      vg.lineTo(jx, jy)
      vg.lineTo(ex, ey)
    end
    vg.setStrokeColor(pal.obsInk, 0.90)
    vg.setLineWidth(2.6)
    vg.stroke()
    if prog > 0.35 then
      vg.setStrokeColor(isP3 and "#ff5e3a" or "#ff9a36", 0.55 + prog * 0.40)
      vg.setLineWidth(1.15)
      vg.stroke()
    end

    -- 3 tiny lifting obsidian flecks
    if prog > 0.20 then
      local lift = (prog - 0.20) * 10
      for fi = 1, 3 do
        local ang = fi * 2.1 + i * 0.9
        local fx = px + cos(ang) * (14 + fi * 3)
        local fy = py + 3 + sin(ang) * 8 - lift * (0.5 + fi * 0.16)
        local s = 3.2 + (fi == 1 and 1.0 or 0)
        RUBBLE_QUAD[1], RUBBLE_QUAD[2] = fx - s, fy + 1
        RUBBLE_QUAD[3], RUBBLE_QUAD[4] = fx - s * 0.3, fy - s * 0.9
        RUBBLE_QUAD[5], RUBBLE_QUAD[6] = fx + s * 0.9, fy - s * 0.2
        RUBBLE_QUAD[7], RUBBLE_QUAD[8] = fx + s * 0.4, fy + s * 0.7
        vg.setFillColor((fi == 1) and pal.obsLit or pal.obsMid)
        tracePolyN(RUBBLE_QUAD, 8); vg.fill()
        vg.setStrokeColor(pal.obsInk, 0.92); vg.setLineWidth(1.0)
        tracePolyN(RUBBLE_QUAD, 8); vg.stroke()
      end
    end

    -- Faceted obsidian-gold tip piercing upward at center
    local h = 22 * prog
    if h > 1.5 then
      vg.setFillColor(pal.obsMid)
      vg.beginPath()
      vg.moveTo(px - 11, py + 5); vg.lineTo(px, py - h); vg.lineTo(px, py + 6)
      vg.closePath(); vg.fill()
      vg.setFillColor(pal.obsDark)
      vg.beginPath()
      vg.moveTo(px, py - h); vg.lineTo(px + 11, py + 5); vg.lineTo(px, py + 6)
      vg.closePath(); vg.fill()
      vg.setStrokeColor(pal.goldMid, 0.95); vg.setLineWidth(1.2)
      vg.beginPath(); vg.moveTo(px, py - h); vg.lineTo(px, py + 6); vg.stroke()
      vg.beginPath()
      vg.moveTo(px - 11, py + 5); vg.lineTo(px, py - h); vg.lineTo(px + 11, py + 5); vg.lineTo(px, py + 6)
      vg.closePath()
      vg.setStrokeColor(pal.obsInk, 0.95); vg.setLineWidth(1.8); vg.stroke()
      vg.setStrokeColor(hotCol, 0.85); vg.setLineWidth(0.95); vg.stroke()
    end
  end

  vg.pop()
end

-- ============================================================================
-- 2. Residual Pillar Remains (Elaborate fractured stump + cavity + shards)
-- ============================================================================
function M.drawPillarRemain(rem, _fc, mobAlpha)
  if not rem or not rem.active or (rem.life or 0) <= 0 then return end
  local fade = clamp01((rem.life or 0) / 45)
  local aMul = (mobAlpha or 1.0) * fade
  if aMul <= 0.008 then return end

  local rx, ry = rem.x or 0, rem.y or 0
  local r = rem.radius or 28
  local seed = rem.seed or 0
  local pal = selectPalette(false, rem.isP2, rem.isP3)
  local detail = not graphicsQuality.isPerformance()
  local isCrash = not not rem.isChargeCrash
  local side = ((floor(seed * 10) % 2) == 0) and 1 or -1

  vg.push()
  vg.mulAlpha(aMul)
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  -- 1. Fracture bed crater + contact shadow
  vg.setFillGradient(setRad(SHARED.pillarCrater, rx, ry + 7, 2, rx, ry + 7, r * 1.32))
  vg.fillEllipse(rx, ry + 7, r * 1.30, r * 0.54, 0, detail and 18 or 12)
  vg.setFillGradient(nil)

  -- 2. Truncated fractured stump (2 strictly convex quads: left lit, right shade)
  local bxL, byL = rx - r * 0.72, ry + 6
  local bxM, byM = rx + side * 2, ry + 11
  local bxR, byR = rx + r * 0.70, ry + 6
  local txL, tyL = rx - r * 0.56, ry - 8 - (side > 0 and 2.5 or 0)
  local txM, tyM = rx + side * 3, ry - 3
  local txR, tyR = rx + r * 0.54, ry - 7 - (side < 0 and 3.0 or 0)

  REM_L[1], REM_L[2] = bxL, byL
  REM_L[3], REM_L[4] = txL, tyL
  REM_L[5], REM_L[6] = txM, tyM
  REM_L[7], REM_L[8] = bxM, byM
  vg.setFillColor(pal.obsMid)
  tracePolyN(REM_L, 8); vg.fill()

  REM_R[1], REM_R[2] = bxM, byM
  REM_R[3], REM_R[4] = txM, tyM
  REM_R[5], REM_R[6] = txR, tyR
  REM_R[7], REM_R[8] = bxR, byR
  vg.setFillColor(pal.obsDark)
  tracePolyN(REM_R, 8); vg.fill()

  -- Gold fracture edge accent & crisp ink contour
  vg.setStrokeColor(pal.goldDark, 0.85); vg.setLineWidth(1.25)
  vg.beginPath(); vg.moveTo(txL, tyL); vg.lineTo(txM, tyM); vg.lineTo(txR, tyR); vg.stroke()
  vg.setStrokeColor(pal.goldMid, 0.75); vg.setLineWidth(1.0)
  vg.beginPath(); vg.moveTo(bxM, byM); vg.lineTo(txM, tyM); vg.stroke()

  vg.setStrokeColor(pal.obsInk, 0.94); vg.setLineWidth(1.6)
  tracePolyN(REM_L, 8); vg.stroke()
  tracePolyN(REM_R, 8); vg.stroke()

  -- 3. Dark inner hollow fracture cavity with cooling ember glow
  vg.setFillColor("#09050c", 0.90)
  vg.fillEllipse(rx + side * 0.5, ry - 4.2, r * 0.48, 4.0, side * 0.08, 12)
  vg.setFillColor(rem.isP3 and "#ff3824" or "#ff8a24", isCrash and 0.46 or 0.24)
  vg.fillEllipse(rx + side * 0.5, ry - 3.8, r * 0.28, 2.2, 0, 10)
  vg.setStrokeColor(pal.obsInk, 0.90); vg.setLineWidth(1.1)
  vg.strokeEllipse(rx + side * 0.5, ry - 4.2, r * 0.48, 4.0, side * 0.08, 12)

  -- 4. 3 scattered obsidian shards with gold bevel ridge
  for s = 1, 3 do
    local ang = seed + s * 2.12 + (side * 0.32)
    local dist = (isCrash and 1.12 or 0.96) * r + (s == 2 and 4 or 0)
    local sx = rx + cos(ang) * dist
    local sy = ry + 6 + sin(ang) * (dist * 0.36)
    local sw = (s == 1) and 6.8 or ((s == 2) and 5.4 or 4.6)
    local sh = (s == 2) and 4.4 or 3.4
    vg.push()
    vg.translate(sx, sy)
    vg.rotate(ang * 0.55)
    REM_SHARD[1], REM_SHARD[2] = -sw, sh * 0.25
    REM_SHARD[3], REM_SHARD[4] = -sw * 0.32, -sh
    REM_SHARD[5], REM_SHARD[6] =  sw * 0.85, -sh * 0.32
    REM_SHARD[7], REM_SHARD[8] =  sw * 0.52,  sh * 0.72
    vg.setFillColor((s == 1) and pal.obsLit or pal.obsMid)
    tracePolyN(REM_SHARD, 8); vg.fill()
    if s == 1 then
      vg.setStrokeColor(pal.goldLit, 0.82); vg.setLineWidth(1.0)
      vg.beginPath()
      vg.moveTo(REM_SHARD[3], REM_SHARD[4]); vg.lineTo(REM_SHARD[5], REM_SHARD[6])
      vg.stroke()
    end
    vg.setStrokeColor(pal.obsInk, 0.92); vg.setLineWidth(1.2)
    tracePolyN(REM_SHARD, 8); vg.stroke()
    vg.pop()
  end

  vg.pop()
end

function M.drawPillarRemains(boss, fc, mobAlpha)
  if not boss then return end
  local remains = boss.pillarRemains
  if not remains or #remains == 0 then return end
  for i = 1, #remains do
    local rem = remains[i]
    if rem and rem.active and (rem.life or 0) > 0 then
      M.drawPillarRemain(rem, fc, mobAlpha)
    end
  end
end

-- ============================================================================
-- 3. 2.5D Elliptical Resonance Rings (Ground Layer, zero whiteout on stone)
-- ============================================================================
local function drawSingleResonanceRing(pil, fc, isP3)
  local resT = pil and (pil.resonateTimer or 0) or 0
  if resT <= 0 then return end
  local px, py = pil.x or 0, (pil.y or 0) + 6
  local seed = pil.seed or 0
  local rx, ry = 115, 115 * 0.78
  local pulse = 0.72 + 0.28 * sin((fc or 0) * 0.32 + seed)
  local detail = not graphicsQuality.isPerformance()
  local segs = detail and 36 or 24
  local colRgb = isP3 and "#ff5e3a" or "#ffd266"

  -- Subtle dark bed so danger zone reads cleanly over stone
  vg.setFillColor("#18080a", 0.14 * pulse)
  vg.fillEllipse(px, py, rx, ry, 0, segs)

  -- Soft warm tint fill
  vg.setFillColor(isP3 and "#e6392e" or "#f37618", 0.11 * pulse)
  vg.fillEllipse(px, py, rx, ry, 0, segs)

  -- 2 expanding concentric seismic ripples
  for k = 0, 1 do
    local ph = (((fc or 0) * 0.022) + seed * 0.3 + k * 0.5) % 1.0
    local er = 0.22 + ph * 0.78
    local ea = (1 - ph) * 0.56 * pulse
    if ea > 0.03 then
      vg.setStrokeColor(colRgb, ea)
      vg.setLineWidth(1.9)
      vg.strokeEllipse(px, py, rx * er, ry * er, 0, detail and 28 or 18)
    end
  end

  -- Outer dashed danger border with dark ink bed
  local dashPhase = ((fc or 0) * 0.004) % TAU
  local dashCol = isP3 and "#ff7a52" or "#ffe082"
  vg.setStrokeColor("#0c0912", 0.50)
  vg.setLineWidth(3.6)
  strokeDashedEllipse(px, py, rx, ry, 36, 0.58, dashPhase)
  vg.setStrokeColor(dashCol, 0.96 * pulse)
  vg.setLineWidth(2.3)
  strokeDashedEllipse(px, py, rx, ry, 36, 0.58, dashPhase)
end

function M.drawPillarResonanceRings(boss, fc, mobAlpha)
  if not boss then return end
  local pillars = boss.pillars
  if not pillars or #pillars == 0 then return end
  local aMul = mobAlpha or 1.0
  if aMul <= 0.005 then return end
  local any = false
  for i = 1, #pillars do
    if pillars[i] and (pillars[i].resonateTimer or 0) > 0 then any = true; break end
  end
  if not any then return end
  local isP3 = not not boss.isPhase3
  vg.push()
  vg.mulAlpha(aMul)
  for i = 1, #pillars do
    drawSingleResonanceRing(pillars[i], fc, isP3)
  end
  vg.pop()
end

-- ============================================================================
-- 4. Destructible Reliquary Basalt Pillar (Single entity, world-space)
-- ============================================================================
function M.drawBasaltPillar(pil, boss, fc, isEnraged, isP3, mobAlpha)
  if not pil then return end
  local aMul = mobAlpha or 1.0
  if aMul <= 0.005 then return end

  local r, seed, hFull, lean, baseW, topW, rise, lifeLeft, fade = computePillarMetrics(pil)
  aMul = aMul * fade
  if aMul <= 0.008 then return end

  local pal = selectPalette(false, isEnraged, isP3)
  local hpVal = pil.hp
  if hpVal == nil then hpVal = 1800 end
  local maxHpVal = max(1, pil.maxHp or 1800)
  local hpPct = clamp01(hpVal / maxHpVal)
  local resT = pil.resonateTimer or 0
  local isFlashing = (pil.hitFlash or 0) > 0
  local isDying = (lifeLeft < 120)
  local warnPulse = isDying and (0.45 + 0.55 * sin((fc or 0) * 0.36 + seed)) or 0
  local detail = not graphicsQuality.isPerformance()
  local useSilhouette = (graphicsQuality.getShadowMode() == "silhouette")

  local shakeX = (hpPct < 0.42 and hpPct > 0) and (sin((fc or 0) * 1.45 + seed * 3.1) * 0.85) or 0
  local px = (pil.x or 0) + shakeX
  local py = pil.y or 0
  local h = hFull * rise

  vg.push()
  vg.mulAlpha(aMul)
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  -- 1. Resonance ring (ground layer when interleaved)
  if resT > 0 and not (boss and boss._worldInterleaved) then
    drawSingleResonanceRing(pil, fc, isP3)
  end

  -- 2. Ground fracture bed + contact shadow (soft AO only in silhouette mode)
  if useSilhouette then
    vg.setFillColor(0, 0, 0, 0.22)
    vg.fillEllipse(px, py + 9, r * 0.96, r * 0.38, 0, 16)
  else
    local shRx = r * (1.20 + 0.14 * rise)
    local shRy = r * 0.50
    vg.setFillGradient(setRad(SHARED.pillarShadow, px + 8 * rise, py + 10, 2, px + 8 * rise, py + 10, max(8, shRx)))
    vg.fillEllipse(px + 8 * rise, py + 10, shRx, shRy, 0.08, detail and 18 or 12)
    vg.setFillGradient(nil)
  end

  vg.setFillGradient(setRad(SHARED.pillarCrater, px, py + 8, 2, px, py + 8, r * 1.18))
  vg.fillEllipse(px, py + 8, r * 1.15, r * 0.46, 0, detail and 16 or 12)
  vg.setFillGradient(nil)

  if detail then
    vg.beginPath()
    for ci = 0, 3 do
      local ang = 0.55 + ci * 1.54 + seed * 0.35
      local ca, sa = cos(ang), sin(ang)
      vg.moveTo(px + ca * (r * 0.58), py + 8 + sa * (r * 0.22))
      vg.lineTo(px + ca * (r * 1.06), py + 8 + sa * (r * 0.42))
    end
    vg.setStrokeColor(pal.obsInk, 0.78)
    vg.setLineWidth(1.5)
    vg.stroke()
    if isDying then
      vg.setStrokeColor(isP3 and "#ff4d36" or "#ff8a24", warnPulse * 0.72)
      vg.setLineWidth(1.0)
      vg.stroke()
    end
  end

  -- 3. Four convex basalt rubble slabs encircling pillar foot (kept above py + 22 HP bar)
  for i = 1, #PILLAR_RUBBLE_OFFS do
    local rb = PILLAR_RUBBLE_OFFS[i]
    local jx = sin(seed * 1.9 + i * 2.3) * 1.6
    local jy = cos(seed * 1.7 + i * 1.9) * 0.9
    vg.push()
    vg.translate(px + rb.dx + jx, py + rb.dy + jy)
    vg.rotate(rb.r + sin(seed + i) * 0.12)
    RUBBLE_QUAD[1], RUBBLE_QUAD[2] = -rb.w * 0.50, -rb.h * 0.36
    RUBBLE_QUAD[3], RUBBLE_QUAD[4] =  rb.w * 0.48, -rb.h * 0.52
    RUBBLE_QUAD[5], RUBBLE_QUAD[6] =  rb.w * 0.54,  rb.h * 0.48
    RUBBLE_QUAD[7], RUBBLE_QUAD[8] = -rb.w * 0.46,  rb.h * 0.44
    vg.setFillColor((rb.tone == 1) and pal.obsMid or pal.obsDark)
    tracePolyN(RUBBLE_QUAD, 8); vg.fill()
    vg.setStrokeColor(isDying and (isP3 and "#ff5e3a" or "#ff9a36") or pal.obsLit, isDying and (0.35 + warnPulse * 0.55) or 0.58)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(RUBBLE_QUAD[1], RUBBLE_QUAD[2]); vg.lineTo(RUBBLE_QUAD[3], RUBBLE_QUAD[4])
    vg.stroke()
    vg.setStrokeColor(pal.obsInk, 0.94)
    vg.setLineWidth(1.25)
    tracePolyN(RUBBLE_QUAD, 8); vg.stroke()
    vg.pop()
  end

  if h > 2.5 then
    -- Base & top shaft vertices
    local bxL, byL = px - baseW, py + 5
    local bxM, byM = px + lean * 0.25 - baseW * 0.08, py + 11.5
    local bxR, byR = px + baseW, py + 5
    local txL, tyL = px - topW + lean * 0.85, py - h + 5
    local txM, tyM = px + lean - topW * 0.06, py - h + 10.5
    local txR, tyR = px + topW + lean * 0.85, py - h + 5

    -- Stepped capitel overhang & crown vertices
    local cw = topW * 1.12
    local capDrop = min(7.5, max(2.0, h * 0.14))
    local skL, skyL = txL - (cw - topW), tyL
    local skM, skyM = txM, tyM + 1.0
    local skR, skyR = txR + (cw - topW), tyR
    local ctL, ctyL = skL, skyL - capDrop
    local ctM, ctyM = skM, skyM - capDrop
    local ctR, ctyR = skR, skyR - capDrop
    local apexX, apexY = px + lean, py - h - capDrop * 1.18

    if isFlashing then
      -- Split into strictly convex shaft + capitel fills (tri == 0) with unified outer stroke
      vg.setFillColor("#fff2c6")
      POLY_COL_L[1], POLY_COL_L[2] = bxL, byL
      POLY_COL_L[3], POLY_COL_L[4] = txL, tyL
      POLY_COL_L[5], POLY_COL_L[6] = txM, tyM
      POLY_COL_L[7], POLY_COL_L[8] = bxM, byM
      tracePolyN(POLY_COL_L, 8); vg.fill()
      POLY_COL_R[1], POLY_COL_R[2] = bxM, byM
      POLY_COL_R[3], POLY_COL_R[4] = txM, tyM
      POLY_COL_R[5], POLY_COL_R[6] = txR, tyR
      POLY_COL_R[7], POLY_COL_R[8] = bxR, byR
      tracePolyN(POLY_COL_R, 8); vg.fill()
      POLY_SKIRT_L[1], POLY_SKIRT_L[2] = skL, skyL
      POLY_SKIRT_L[3], POLY_SKIRT_L[4] = ctL, ctyL
      POLY_SKIRT_L[5], POLY_SKIRT_L[6] = ctM, ctyM
      POLY_SKIRT_L[7], POLY_SKIRT_L[8] = skM, skyM
      tracePolyN(POLY_SKIRT_L, 8); vg.fill()
      POLY_SKIRT_R[1], POLY_SKIRT_R[2] = skM, skyM
      POLY_SKIRT_R[3], POLY_SKIRT_R[4] = ctM, ctyM
      POLY_SKIRT_R[5], POLY_SKIRT_R[6] = ctR, ctyR
      POLY_SKIRT_R[7], POLY_SKIRT_R[8] = skR, skyR
      tracePolyN(POLY_SKIRT_R, 8); vg.fill()
      POLY_CAP_TOP[1], POLY_CAP_TOP[2] = ctL, ctyL
      POLY_CAP_TOP[3], POLY_CAP_TOP[4] = apexX, apexY
      POLY_CAP_TOP[5], POLY_CAP_TOP[6] = ctR, ctyR
      POLY_CAP_TOP[7], POLY_CAP_TOP[8] = ctM, ctyM
      tracePolyN(POLY_CAP_TOP, 8); vg.fill()
      vg.beginPath()
      vg.moveTo(bxL, byL); vg.lineTo(txL, tyL); vg.lineTo(skL, skyL); vg.lineTo(ctL, ctyL); vg.lineTo(apexX, apexY)
      vg.lineTo(ctR, ctyR); vg.lineTo(skR, skyR); vg.lineTo(txR, tyR); vg.lineTo(bxR, byR); vg.lineTo(bxM, byM)
      vg.closePath()
      vg.setStrokeColor("#ff9f43"); vg.setLineWidth(2.2); vg.stroke()
    else
      -- 4A. Main 3-plane obsidian-plum shaft (left lit, bevel facet, right shade, deep right edge)
      POLY_COL_L[1], POLY_COL_L[2] = bxL, byL
      POLY_COL_L[3], POLY_COL_L[4] = txL, tyL
      POLY_COL_L[5], POLY_COL_L[6] = txM, tyM
      POLY_COL_L[7], POLY_COL_L[8] = bxM, byM
      vg.setFillColor(pal.obsMid)
      tracePolyN(POLY_COL_L, 8); vg.fill()

      -- Sunlit left facet wedge
      POLY_FACET[1], POLY_FACET[2] = bxL, byL
      POLY_FACET[3], POLY_FACET[4] = txL, tyL
      POLY_FACET[5], POLY_FACET[6] = txL + (txM - txL) * 0.42, tyL + (tyM - tyL) * 0.42
      POLY_FACET[7], POLY_FACET[8] = bxL + (bxM - bxL) * 0.36, byL + (byM - byL) * 0.36
      vg.setFillColor(pal.obsFacet, 0.34)
      tracePolyN(POLY_FACET, 8); vg.fill()

      -- Shaded right face
      POLY_COL_R[1], POLY_COL_R[2] = bxM, byM
      POLY_COL_R[3], POLY_COL_R[4] = txM, tyM
      POLY_COL_R[5], POLY_COL_R[6] = txR, tyR
      POLY_COL_R[7], POLY_COL_R[8] = bxR, byR
      vg.setFillColor(pal.obsDark)
      tracePolyN(POLY_COL_R, 8); vg.fill()

      if detail then
        -- Far-right deep shadow wedge
        POLY_SHD_R[1], POLY_SHD_R[2] = bxM + (bxR - bxM) * 0.54, byM + (byR - byM) * 0.54
        POLY_SHD_R[3], POLY_SHD_R[4] = txM + (txR - txM) * 0.54, tyM + (tyR - tyM) * 0.54
        POLY_SHD_R[5], POLY_SHD_R[6] = txR, tyR
        POLY_SHD_R[7], POLY_SHD_R[8] = bxR, byR
        vg.setFillColor(pal.obsInk, 0.42)
        tracePolyN(POLY_SHD_R, 8); vg.fill()
      end

      -- Recessed collar band / relief groove at 76% shaft height
      if rise > 0.35 then
        local t = 0.76
        local cLx = bxL + (txL - bxL) * t; local cLy = byL + (tyL - byL) * t
        local cMx = bxM + (txM - bxM) * t; local cMy = byM + (tyM - byM) * t
        local cRx = bxR + (txR - bxR) * t; local cRy = byR + (tyR - byR) * t
        vg.beginPath()
        vg.moveTo(cLx + 1.5, cLy); vg.lineTo(cMx, cMy); vg.lineTo(cRx - 1.5, cRy)
        vg.setStrokeColor(pal.obsInk, 0.88); vg.setLineWidth(2.6); vg.stroke()
        vg.setStrokeColor(pal.goldDark, 0.78); vg.setLineWidth(0.95); vg.stroke()
      end

      -- Contained 45°/90° incandescent circuits (no outer border whiteout!)
      if rise > 0.28 then
        local isHot = (resT > 0) or isP3
        local circInt = (resT > 0) and 1.0 or (isP3 and 0.76 or (isEnraged and 0.58 or 0.40))
        local circW = (resT > 0) and (1.95 + sin((fc or 0) * 0.38) * 0.35) or 1.25
        local cTop = 0.68
        local lAx = bxL + (bxM - bxL) * 0.62; local lAy = byL + (byM - byL) * 0.62 - 3
        local lBx = lAx + (txL - bxL) * 0.22; local lBy = lAy - h * 0.28
        local lCx = lBx - 4.2;                 local lCy = lBy - h * 0.14
        local lDx = lCx + (txL - bxL) * 0.12; local lDy = byM + (tyM - byM) * cTop - 2
        CIRC_PIL_L[1], CIRC_PIL_L[2] = lAx, lAy
        CIRC_PIL_L[3], CIRC_PIL_L[4] = lBx, lBy
        CIRC_PIL_L[5], CIRC_PIL_L[6] = lCx, lCy
        CIRC_PIL_L[7], CIRC_PIL_L[8] = lDx, lDy
        drawCircuitPolyline(CIRC_PIL_L, 8, pal, circInt, circW, isHot)

        local rAx = bxM + (bxR - bxM) * 0.36; local rAy = byM + (byR - byM) * 0.36 - 3
        local rBx = rAx + (txR - bxR) * 0.18; local rBy = rAy - h * 0.30
        local rCx = rBx + 3.6;                 local rCy = rBy - h * 0.14
        local rDx = rCx + (txR - bxR) * 0.10; local rDy = byM + (tyM - byM) * cTop - 2
        CIRC_PIL_R[1], CIRC_PIL_R[2] = rAx, rAy
        CIRC_PIL_R[3], CIRC_PIL_R[4] = rBx, rBy
        CIRC_PIL_R[5], CIRC_PIL_R[6] = rCx, rCy
        CIRC_PIL_R[7], CIRC_PIL_R[8] = rDx, rDy
        drawCircuitPolyline(CIRC_PIL_R, 8, pal, circInt, circW, isHot)
      end

      -- 4B. Reactive progressive damage cracks based on hpPct
      if hpPct < 0.72 and rise > 0.30 then
        local c0x = bxL + (txL - bxL) * 0.62 + 3
        local c0y = byL + (tyL - byL) * 0.62
        local c1x = bxM + (txM - bxM) * 0.44 - 1.5
        local c1y = byM + (tyM - byM) * 0.44
        local c2x = bxM + (txM - bxM) * 0.22 + 5
        local c2y = byM + (tyM - byM) * 0.22
        vg.beginPath()
        vg.moveTo(c0x, c0y); vg.lineTo(c1x, c1y); vg.lineTo(c2x, c2y)
        if hpPct < 0.42 then
          vg.moveTo(c1x, c1y)
          vg.lineTo(bxR + (txR - bxR) * 0.38 - 4, byR + (tyR - byR) * 0.38)
          vg.moveTo(c1x, c1y)
          vg.lineTo(bxL + (txL - bxL) * 0.26 + 5, byL + (tyL - byL) * 0.26)
        end
        vg.setStrokeColor(pal.obsInk, 0.94)
        vg.setLineWidth((hpPct < 0.42) and 3.4 or 2.8)
        vg.stroke()
        vg.setStrokeColor((hpPct < 0.42) and "#ff8a24" or pal.circuitGlow, (hpPct < 0.42) and 0.92 or 0.72)
        vg.setLineWidth((hpPct < 0.42) and 1.55 or 1.2)
        vg.stroke()
        if hpPct < 0.42 then
          vg.setStrokeColor("#fff3cc", 0.85)
          vg.setLineWidth(0.70)
          vg.stroke()
        end
      end

      -- Center gold ridge spine & crisp outer shaft ink contour
      vg.setStrokeColor(pal.goldMid, 0.88); vg.setLineWidth(1.35)
      vg.beginPath(); vg.moveTo(bxM, byM - 1); vg.lineTo(txM, tyM); vg.stroke()
      if detail then
        vg.setStrokeColor(pal.goldHi, 0.78); vg.setLineWidth(0.95)
        vg.beginPath()
        vg.moveTo(bxM + (txM - bxM) * 0.48, byM + (tyM - byM) * 0.48)
        vg.lineTo(txM, tyM)
        vg.stroke()
      end
      vg.setStrokeColor(pal.obsInk, 0.96); vg.setLineWidth(2.1)
      vg.beginPath()
      vg.moveTo(bxL, byL); vg.lineTo(txL, tyL); vg.lineTo(txR, tyR); vg.lineTo(bxR, byR); vg.lineTo(bxM, byM)
      vg.closePath(); vg.stroke()
      vg.setStrokeColor(pal.goldDark, 0.65); vg.setLineWidth(1.0)
      vg.beginPath()
      vg.moveTo(bxL + 1.2, byL - 1); vg.lineTo(txL + 1.0, tyL + 1)
      vg.moveTo(bxR - 1.2, byR - 1); vg.lineTo(txR - 1.0, tyR + 1)
      vg.stroke()

      -- 4C. Stepped chamfered capitel (2 convex skirt quads + convex top diamond cap)
      POLY_SKIRT_L[1], POLY_SKIRT_L[2] = skL, skyL
      POLY_SKIRT_L[3], POLY_SKIRT_L[4] = ctL, ctyL
      POLY_SKIRT_L[5], POLY_SKIRT_L[6] = ctM, ctyM
      POLY_SKIRT_L[7], POLY_SKIRT_L[8] = skM, skyM
      vg.setFillColor(pal.obsLit)
      tracePolyN(POLY_SKIRT_L, 8); vg.fill()

      POLY_SKIRT_R[1], POLY_SKIRT_R[2] = skM, skyM
      POLY_SKIRT_R[3], POLY_SKIRT_R[4] = ctM, ctyM
      POLY_SKIRT_R[5], POLY_SKIRT_R[6] = ctR, ctyR
      POLY_SKIRT_R[7], POLY_SKIRT_R[8] = skR, skyR
      vg.setFillColor(pal.obsDark)
      tracePolyN(POLY_SKIRT_R, 8); vg.fill()

      POLY_CAP_TOP[1], POLY_CAP_TOP[2] = ctL, ctyL
      POLY_CAP_TOP[3], POLY_CAP_TOP[4] = apexX, apexY
      POLY_CAP_TOP[5], POLY_CAP_TOP[6] = ctR, ctyR
      POLY_CAP_TOP[7], POLY_CAP_TOP[8] = ctM, ctyM
      vg.setFillColor((resT > 0) and pal.cavityWarm or pal.obsFacet)
      tracePolyN(POLY_CAP_TOP, 8); vg.fill()

      -- Capitel trim & ink silhouette
      vg.setStrokeColor(pal.goldMid, 0.90); vg.setLineWidth(1.2)
      vg.beginPath()
      vg.moveTo(ctL, ctyL); vg.lineTo(ctM, ctyM); vg.lineTo(ctR, ctyR)
      vg.moveTo(ctM, ctyM); vg.lineTo(skM, skyM)
      vg.stroke()
      vg.setStrokeColor(pal.goldHi, 0.85); vg.setLineWidth(1.0)
      vg.beginPath(); vg.moveTo(ctL, ctyL); vg.lineTo(apexX, apexY); vg.stroke()
      vg.setStrokeColor(pal.obsInk, 0.96); vg.setLineWidth(1.9)
      vg.beginPath()
      vg.moveTo(skL, skyL); vg.lineTo(ctL, ctyL); vg.lineTo(apexX, apexY); vg.lineTo(ctR, ctyR); vg.lineTo(skR, skyR); vg.lineTo(skM, skyM)
      vg.closePath(); vg.stroke()

      -- Detached small obsidian chip at upper-right rim when hpPct < 0.42
      if hpPct < 0.42 and rise > 0.45 then
        local chipX = ctR + 4.5 + sin((fc or 0) * 0.12 + seed) * 0.8
        local chipY = ctyR - 2.5
        POLY_CHIP[1], POLY_CHIP[2] = chipX - 3.6, chipY + 2.2
        POLY_CHIP[3], POLY_CHIP[4] = chipX - 1.2, chipY - 3.2
        POLY_CHIP[5], POLY_CHIP[6] = chipX + 4.0, chipY - 1.0
        POLY_CHIP[7], POLY_CHIP[8] = chipX + 2.2, chipY + 3.0
        vg.setFillColor(pal.obsLit)
        tracePolyN(POLY_CHIP, 8); vg.fill()
        vg.setStrokeColor(pal.obsInk, 0.94); vg.setLineWidth(1.1)
        tracePolyN(POLY_CHIP, 8); vg.stroke()
      end

      -- Subtle localized resonance halo strictly around capitel (preserves dark stone below!)
      if resT > 0 and detail then
        local gDesc = isP3 and SHARED.pillarResGlowP3 or SHARED.pillarResGlow
        local gY = (apexY + ctyM) * 0.5
        local gR = 24 + sin((fc or 0) * 0.35 + seed) * 3.5
        vg.setFillGradient(setRad(gDesc, apexX, gY, 2, apexX, gY, gR))
        vg.fillCircle(apexX, gY, gR, 18)
        vg.setFillGradient(nil)
      end

      -- Top gold pyramid stud / gem seated flush on capitel diamond
      if rise > 0.38 then
        drawGoldPyramidStud(apexX, (apexY + ctyM) * 0.52 + 2.2, 3.1, pal, (resT > 0) and 1.0 or (isP3 and 0.65 or 0.22))
      end
    end
  end

  -- 5. Clean horizontal durability bar beneath base (ZERO 2D arc cutting the pillar!)
  if hpVal < maxHpVal and hpVal > 0 then
    local bw, bh = 34, 4
    local bx = px - bw * 0.5
    local by = py + 20
    vg.setFillColor("#0c0912", 0.92)
    vg.fillRect(bx - 1, by - 1, bw + 2, bh + 2)
    local fillCol = (hpPct > 0.5) and "#e3bc68" or ((hpPct > 0.25) and "#ff8a24" or "#ff4757")
    vg.setFillColor(fillCol, 0.96)
    vg.fillRect(bx, by, max(2, bw * hpPct), bh)
  end

  vg.pop()
end

function M.drawBasaltPillars(boss, fc, isEnraged, isP3, mobAlpha)
  if not boss then return end
  M.drawPillarRemains(boss, fc, mobAlpha)
  M.drawPendingPillars(boss, fc, isEnraged, isP3, mobAlpha)
  local pillars = boss.pillars
  if not pillars or #pillars == 0 then return end
  for i = 1, #pillars do
    M.drawBasaltPillar(pillars[i], boss, fc, isEnraged, isP3, mobAlpha)
  end
end

-- ============================================================================
-- 5. Thermal Vents — Beneficial Emerald-Turquoise & Gold Reliquary Fonts (Phase 3)
-- ============================================================================
local VENT_PAL = mats.VENT_PAL
local VENT_PLATE = { 0, 0, 0, 0, 0, 0, 0, 0 }
local VENT_PLATES = {
  { ang = 0,          dx =  0,  dy = -9.5, wIn = 6.2, wOut = 8.4, h = 4.2, sy = -1 }, -- N
  { ang = PI * 0.5,   dx = 16.5, dy = 0,   wIn = 4.0, wOut = 5.4, h = 4.8, sx =  1 }, -- E
  { ang = PI,         dx =  0,  dy =  9.5, wIn = 6.8, wOut = 9.0, h = 4.6, sy =  1 }, -- S
  { ang = PI * 1.5,   dx = -16.5, dy = 0,  wIn = 4.0, wOut = 5.4, h = 4.8, sx = -1 }, -- W
}
local VENT_MOTE_XS = { -9.5, 1.5, 10.0 }

function M.drawThermalVent(vent, fc, mobAlpha, nearPlayer)
  if not vent or not vent.active then return end
  local life = vent.life
  if life ~= nil and life <= 0 then return end
  local fade = (life ~= nil and life < 45) and clamp01(life / 45) or 1.0
  local aMul = (mobAlpha or 1.0) * fade
  if aMul <= 0.008 then return end

  local t = fc or 0
  local phase = vent.pulsePhase or 0
  local vx, vy = vent.x or 0, vent.y or 0
  local r = vent.radius or 32
  local maxLife = max(1, vent.maxLife or 660)
  local lifeFrac = (life ~= nil) and clamp01(life / maxLife) or 1.0
  local expiring = (life ~= nil and life < 150)
  local blink = expiring and (0.58 + 0.42 * sin(t * 0.38 + phase)) or 1.0
  local near = (nearPlayer == true) or (vent._nearPlayer == true)
  local nearMul = near and 1.25 or 1.0
  local breath = 0.90 + 0.10 * sin(t * 0.09 + phase)
  local detail = not graphicsQuality.isPerformance()

  vg.push()
  vg.mulAlpha(aMul)
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  -- Layer 1: Soft 2.5D elliptical emerald-turquoise aura on ground
  local auraRx = r * (1.24 + 0.08 * sin(t * 0.09 + phase)) * (near and 1.08 or 1.0)
  local auraRy = auraRx * 0.56
  vg.setFillGradient(setRad(SHARED.ventAura, vx, vy + 2, 2, vx, vy + 2, max(8, auraRx)))
  vg.fillEllipse(vx, vy + 2, auraRx, auraRy, 0, detail and 24 or 16)
  vg.setFillGradient(nil)

  -- Layer 5 (ground plane): Subtle expanding proximity pulse when player < 110px
  if near then
    local np = ((t * 0.032 + phase) % 1.0)
    local pRx = r * (0.78 + np * 0.58)
    local pRy = pRx * 0.56
    vg.setStrokeColor(VENT_PAL.bright, (1 - np) * 0.52)
    vg.setLineWidth(1.8)
    vg.strokeEllipse(vx, vy + 2, pRx, pRy, 0, detail and 24 or 16)
  end

  -- Layer 3: 2.5D elliptical remaining-duration ring (track + depleting emerald-gold arc)
  local arcRx = r * 0.96
  local arcRy = arcRx * 0.56
  vg.setStrokeColor(VENT_PAL.obsInk, 0.52)
  vg.setLineWidth(3.6)
  vg.strokeEllipse(vx, vy + 2, arcRx, arcRy, 0, detail and 28 or 18)
  vg.setStrokeColor(VENT_PAL.deep, 0.65)
  vg.setLineWidth(1.5)
  strokeDashedEllipse(vx, vy + 2, arcRx, arcRy, 18, 0.52, t * 0.004)
  if lifeFrac > 0.015 then
    local arcCol = (expiring or near) and VENT_PAL.goldSpark or VENT_PAL.bright
    local arcSegs = max(4, floor((detail and 28 or 18) * lifeFrac + 0.5))
    vg.setStrokeColor(VENT_PAL.obsInk, 0.68)
    vg.setLineWidth(near and 4.2 or 3.8)
    strokeEllipticalArc(vx, vy + 2, arcRx, arcRy, -PI * 0.5, TAU * lifeFrac, arcSegs)
    vg.setStrokeColor(arcCol, min(1.0, 0.88 * blink * nearMul))
    vg.setLineWidth(near and 2.5 or 2.1)
    strokeEllipticalArc(vx, vy + 2, arcRx, arcRy, -PI * 0.5, TAU * lifeFrac, arcSegs)
  end

  -- Layer 2: Reliquary stone & antique gold nozzle + pulsing luminous turquoise well
  -- Grounded stone collar base
  vg.setFillColor(VENT_PAL.obsDark, 0.92)
  vg.fillEllipse(vx, vy + 3, 21.5, 12.2, 0, detail and 20 or 14)
  vg.setStrokeColor(VENT_PAL.obsInk, 0.96)
  vg.setLineWidth(1.8)
  vg.strokeEllipse(vx, vy + 3, 21.5, 12.2, 0, detail and 20 or 14)

  -- Inner recessed luminous pool
  vg.setFillColor(VENT_PAL.deep, 0.94)
  vg.fillEllipse(vx, vy + 2, 16.5, 9.2, 0, detail and 18 or 12)
  vg.setFillGradient(setRad(SHARED.ventCore, vx, vy + 1.5, 1.5, vx, vy + 2, 16.5 * breath))
  vg.fillEllipse(vx, vy + 2, 15.8 * breath, 8.8 * breath, 0, detail and 18 or 12)
  vg.setFillGradient(nil)
  vg.setStrokeColor(VENT_PAL.goldMid, 0.85)
  vg.setLineWidth(1.1)
  vg.strokeEllipse(vx, vy + 2, 16.5, 9.2, 0, detail and 18 or 12)

  -- 4 low beveled obsidian-plum & gold keystone plates around the mouth (all convex quads)
  for i = 1, 4 do
    local pl = VENT_PLATES[i]
    if pl.sy then
      local yIn = vy + 2 + pl.sy * 7.8
      local yOut = yIn + pl.sy * pl.h
      VENT_PLATE[1], VENT_PLATE[2] = vx - pl.wIn,  yIn
      VENT_PLATE[3], VENT_PLATE[4] = vx + pl.wIn,  yIn
      VENT_PLATE[5], VENT_PLATE[6] = vx + pl.wOut, yOut
      VENT_PLATE[7], VENT_PLATE[8] = vx - pl.wOut, yOut
    else
      local xIn = vx + pl.sx * 14.8
      local xOut = xIn + pl.sx * pl.h
      VENT_PLATE[1], VENT_PLATE[2] = xIn,  vy + 2 - pl.wIn
      VENT_PLATE[3], VENT_PLATE[4] = xOut, vy + 2 - pl.wOut
      VENT_PLATE[5], VENT_PLATE[6] = xOut, vy + 2 + pl.wOut
      VENT_PLATE[7], VENT_PLATE[8] = xIn,  vy + 2 + pl.wIn
    end
    vg.setFillColor((i == 1 or i == 4) and VENT_PAL.obsLit or VENT_PAL.obsMid)
    tracePolyN(VENT_PLATE, 8); vg.fill()
    vg.setStrokeColor(VENT_PAL.obsInk, 0.94); vg.setLineWidth(1.8)
    tracePolyN(VENT_PLATE, 8); vg.stroke()
    vg.setStrokeColor(near and VENT_PAL.goldSpark or VENT_PAL.goldMid, 0.88); vg.setLineWidth(0.95)
    tracePolyN(VENT_PLATE, 8); vg.stroke()
  end

  -- Layer 4: Rising emerald-gold essence motes (universal positive buff signal)
  local moteCount = detail and 3 or 1
  for m = 1, moteCount do
    local mp = ((t * 0.026 + phase * 0.17 + (m - 1) * 0.333) % 1.0)
    local mx = vx + VENT_MOTE_XS[m] + sin(mp * TAU + m) * 2.2
    local my = vy - 1 - mp * 24
    local ma = sin(mp * PI) * 0.92 * min(1.0, nearMul)
    if ma > 0.05 then
      local ms = (m == 2) and 2.5 or 2.0
      vg.setFillColor((m == 2) and VENT_PAL.goldSpark or VENT_PAL.core, ma)
      vg.beginPath()
      vg.moveTo(mx, my - ms * 1.3); vg.lineTo(mx + ms, my)
      vg.lineTo(mx, my + ms * 1.3); vg.lineTo(mx - ms, my)
      vg.closePath(); vg.fill()
    end
  end

  -- Floating faceted reliquary essence crystal centered above well
  local bobY = sin(t * 0.10 + phase) * 3.4
  local cx, cy = vx, vy - 11.5 + bobY
  local crx = near and 7.2 or 6.4
  local cry = near and 10.6 or 9.4

  -- Soft compact glow behind floating diamond
  if detail then
    local gr = near and 15.5 or 12.5
    vg.setFillGradient(setRad(SHARED.ventCore, cx, cy, 1.0, cx, cy, gr))
    vg.fillCircle(cx, cy, gr, 14)
    vg.setFillGradient(nil)
  end

  -- 4 strictly convex crystal facets (top-left bright, top-right mid-bright, bottom-left mid, bottom-right deep)
  vg.setFillColor(VENT_PAL.core)
  vg.beginPath(); vg.moveTo(cx, cy - cry); vg.lineTo(cx, cy); vg.lineTo(cx - crx, cy); vg.closePath(); vg.fill()
  vg.setFillColor(VENT_PAL.bright)
  vg.beginPath(); vg.moveTo(cx, cy - cry); vg.lineTo(cx + crx, cy); vg.lineTo(cx, cy); vg.closePath(); vg.fill()
  vg.setFillColor(VENT_PAL.mid)
  vg.beginPath(); vg.moveTo(cx - crx, cy); vg.lineTo(cx, cy); vg.lineTo(cx, cy + cry); vg.closePath(); vg.fill()
  vg.setFillColor(VENT_PAL.deep)
  vg.beginPath(); vg.moveTo(cx, cy); vg.lineTo(cx + crx, cy); vg.lineTo(cx, cy + cry); vg.closePath(); vg.fill()

  -- Gold bezel & crisp dark silhouette
  vg.beginPath()
  vg.moveTo(cx, cy - cry); vg.lineTo(cx + crx, cy); vg.lineTo(cx, cy + cry); vg.lineTo(cx - crx, cy)
  vg.closePath()
  vg.setStrokeColor(VENT_PAL.obsInk, 0.96); vg.setLineWidth(2.2); vg.stroke()
  vg.setStrokeColor(near and VENT_PAL.goldSpark or VENT_PAL.goldLit, 0.95); vg.setLineWidth(1.1); vg.stroke()

  -- Center specular highlight line
  vg.setStrokeColor(VENT_PAL.core, 0.92); vg.setLineWidth(0.95)
  vg.beginPath(); vg.moveTo(cx, cy - cry * 0.72); vg.lineTo(cx, cy + cry * 0.45); vg.stroke()

  vg.pop()
end

function M.drawThermalVents(boss, fc, mobAlpha)
  if not boss then return end
  local vents = boss.thermalVents
  if not vents or #vents == 0 then return end
  for i = 1, #vents do
    local vent = vents[i]
    if vent and vent.active then
      M.drawThermalVent(vent, fc, mobAlpha, vent._nearPlayer)
    end
  end
end

-- ============================================================================
-- 6. Cast Oblique Shadow Silhouettes for shadowSystem.lua (synced w/ seed metrics)
-- ============================================================================
function M.drawPillarShadowSilhouettes(boss, skewX, flatY, mobAlpha)
  if not boss then return end
  local pillars = boss.pillars
  if not pillars or #pillars == 0 then return end
  local lg = love.graphics
  local sk = skewX or 0.54
  local fy = flatY or 0.38
  local a = 0.72 * (mobAlpha or 1.0)
  if a <= 0.01 then return end

  for i = 1, #pillars do
    local pil = pillars[i]
    if pil then
      local r, _, hFull, lean, baseW, topW, rise, _, fade = computePillarMetrics(pil)
      local px, py = pil.x or 0, (pil.y or 0) + 8
      local h = hFull * rise
      local hwBase = baseW * 0.84
      local hwTop = topW * 1.08
      local tx = px + lean * 0.85 + h * sk
      local ty = py + h * fy

      lg.setColor(1, 1, 1, a * fade)
      lg.ellipse("fill", px, py, r * 0.94, r * 0.38, 14)

      if h > 2 then
        SIL_QUAD[1], SIL_QUAD[2] = px - hwBase, py - 1
        SIL_QUAD[3], SIL_QUAD[4] = px + hwBase, py - 1
        SIL_QUAD[5], SIL_QUAD[6] = tx + hwTop,  ty
        SIL_QUAD[7], SIL_QUAD[8] = tx - hwTop,  ty
        lg.polygon("fill", SIL_QUAD)

        SIL_CAP[1], SIL_CAP[2] = tx - hwTop, ty
        SIL_CAP[3], SIL_CAP[4] = tx + hwTop, ty
        SIL_CAP[5], SIL_CAP[6] = tx + 10 * sk + hwTop * 0.45, ty + 10 * fy
        SIL_CAP[7], SIL_CAP[8] = tx + 10 * sk - hwTop * 0.45, ty + 10 * fy
        lg.polygon("fill", SIL_CAP)
      end
    end
  end
  lg.setColor(1, 1, 1, 1)
end

-- ============================================================================
-- 7. Self-Contained Unit Test (Zero-GC, tri == 0, Pool, Collision, vg balance)
-- ============================================================================
function M.runUnitTest()
  local lg = love.graphics
  local am = require("src.entities.bosses.abyssalMonolith")
  local wfx = require("src.render.bosses.abyssalMonolithWorldFx")
  local prevC = lg.getCanvas()
  local prevQ = graphicsQuality.getVisualQuality()
  local testC = lg.newCanvas(512, 256, { msaa = 0, dpiscale = 1 })

  local ok, err = pcall(function()
    local b = { x = 0, y = 0, radius = 48, hp = 108000, maxHp = 108000, facing = -1 }
    am.init(b, nil)
    assert(b.pillarRemains and #b.pillarRemains == 4, "Boss 2 must pre-allocate 4 pillarRemains slots")

    -- Test pool reuse & FIFO eviction (zero new slots beyond 4)
    for k = 1, 6 do
      am.spawnPillarRemain(b, k * 20, k * 10, 28, k >= 3, k >= 5, k % 2 == 0, k * 1.1)
    end
    assert(#b.pillarRemains == 4, "pillarRemains pool must stay capped at 4")
    local activeCount = 0
    for i = 1, 4 do
      if b.pillarRemains[i].active then activeCount = activeCount + 1 end
    end
    assert(activeCount == 4, "All 4 pillarRemains slots should be active")
    am.clearPillarRemains(b)
    for i = 1, 4 do
      assert(b.pillarRemains[i].active == false, "clearPillarRemains must deactivate slot " .. i)
    end

    -- Test unified player-pillar collision resolver
    b.pillars = { { x = 100, y = 100, radius = 28, hp = 1800, maxHp = 1800, life = 600, riseProg = 1.0 } }
    local p = { x = 108, y = 100, radius = 14, isPhasing = false, dashDuration = 0, ignisDashDuration = 0 }
    am.resolvePillarPlayerCollision(nil, p, b)
    local distAfter = ((p.x - 100) ^ 2 + (p.y - 100) ^ 2) ^ 0.5
    assert(distAfter >= 41.9, "resolvePillarPlayerCollision must push player outside radius+pr, got " .. tostring(distAfter))

    -- Test phasing bypass
    p.x = 108; p.y = 100; p.isPhasing = true
    am.resolvePillarPlayerCollision(nil, p, b)
    assert(p.x == 108 and p.y == 100, "Phasing player must bypass pillar push")

    -- Test all visual states: erupting, 100%, 60%, 30%, resonating, hitFlash, dying
    b.pillars = {
      { x = -140, y = -10, radius = 28, hp = 1800, maxHp = 1800, life = 600, eruptTimer = 8, eruptMaxTimer = 16, riseProg = 0.5, seed = 1.1 },
      { x = -40,  y = 10,  radius = 28, hp = 1080, maxHp = 1800, life = 600, riseProg = 1.0, resonateTimer = 40, seed = 2.4 },
      { x = 60,   y = 0,   radius = 28, hp = 540,  maxHp = 1800, life = 70,  riseProg = 1.0, resonateTimer = 30, seed = 3.7 },
      { x = 150,  y = 15,  radius = 28, hp = 1400, maxHp = 1800, life = 500, riseProg = 1.0, hitFlash = 4, seed = 4.9 },
    }
    am.spawnPillarRemain(b, -80, 50, 28, true, false, true, 0.7)
    b.actionState = "WINDUP_PILLARS"; b.actionTimer = 20; b.maxActionTimer = 42
    b.pendingPillars = { { x = 40, y = -45 } }
    b.thermalVents = {
      { x = -120, y = 50, radius = 32, life = 500, maxLife = 660, active = true, pulsePhase = 0.4, _nearPlayer = false },
      { x = 0,    y = 65, radius = 32, life = 95,  maxLife = 660, active = true, pulsePhase = 1.2, _nearPlayer = true },
      { x = 120,  y = 50, radius = 32, life = 22,  maxLife = 660, active = true, pulsePhase = 2.0, _nearPlayer = false },
    }

    lg.setCanvas({ testC, stencil = true })
    lg.clear(0, 0, 0, 1)
    lg.origin()
    lg.translate(256, 128)
    vg.reset()
    vg.setAlpha(0.75)

    -- Warmup both quality modes + worldFx wrappers
    for _, qMode in ipairs({ "high", "low" }) do
      graphicsQuality.setVisualQuality(qMode)
      M.drawBasaltPillars(b, 45, true, false, 1.0)
      M.drawPillarResonanceRings(b, 45, 1.0)
      M.drawThermalVents(b, 45, 1.0)
      M.drawPillarShadowSilhouettes(b, 0.54, 0.38, 1.0)
    end
    graphicsQuality.setVisualQuality("high")
    wfx.drawBasaltPillars({ x = 50, y = 20, pillars = b.pillars, pillarRemains = b.pillarRemains, pendingPillars = b.pendingPillars, actionState = "WINDUP_PILLARS", actionTimer = 20, maxActionTimer = 42 }, 45, true, false)
    wfx.drawThermalVents({ x = 50, y = 20, thermalVents = b.thermalVents }, 45)

    local tx, ty = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx - 10) < 1e-4 and math.abs(ty - 20) < 1e-4, "vg stack unbalanced in abyssalMonolithPropsRenderer")

    -- Zero-GC & zero-triangulate check over 60 frames (steady-state, GC stopped, JIT flushed)
    local origTri = love.math.triangulate
    local triCalls = 0
    love.math.triangulate = function(...)
      triCalls = triCalls + 1
      return origTri(...)
    end
    local prevJit = jit and jit.status and jit.status()
    if jit and jit.off then jit.off(); jit.flush() end
    collectgarbage("collect"); collectgarbage("collect")
    collectgarbage("stop")
    M.drawBasaltPillars(b, 0, true, false, 1.0)
    M.drawPillarResonanceRings(b, 0, 1.0)
    M.drawThermalVents(b, 0, 1.0)
    M.drawPillarShadowSilhouettes(b, 0.54, 0.38, 1.0)
    local mem0 = collectgarbage("count")
    for f = 1, 60 do
      M.drawBasaltPillars(b, f, true, false, 1.0)
      M.drawPillarResonanceRings(b, f, 1.0)
      M.drawThermalVents(b, f, 1.0)
      M.drawPillarShadowSilhouettes(b, 0.54, 0.38, 1.0)
    end
    local deltaKb = collectgarbage("count") - mem0
    collectgarbage("restart")
    love.math.triangulate = origTri
    if prevJit and jit and jit.on then jit.on() end
    assert(triCalls == 0, "abyssalMonolithPropsRenderer must trigger 0 triangulate calls, got " .. tostring(triCalls))
    assert(deltaKb <= 0.5, "abyssalMonolithPropsRenderer zero-GC drift too high: " .. string.format("%.2fKB", deltaKb))
    print(string.format("[UNIT BOSS2 PROPS FASE3] OK delta=%.2fKB tri=%d", deltaKb, triCalls))
  end)

  graphicsQuality.setVisualQuality(prevQ)
  vg.reset()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  testC:release()
  if not ok then error(err, 2) end
  return true
end

-- ============================================================================
-- 8. Consolidated Fase 7 Zero-GC, Zero-Triangulate & i18n Certification
-- ============================================================================
function M.runZeroGcCertification()
  local lg = love.graphics
  local i18n = require("src.core.i18n")
  local json = require("src.core.json")
  local am = require("src.entities.bosses.abyssalMonolith")
  local wfx = require("src.render.bosses.abyssalMonolithWorldFx")
  local hazRen = require("src.render.hazardsRenderer")
  local slagRen = require("src.render.bosses.magmaSlagRenderer")
  local groundCracks = require("src.render.groundCracks")

  local prevLang = i18n.getLanguage()
  local prevQ = graphicsQuality.getVisualQuality()
  local prevC = lg.getCanvas()
  local prevJit = jit and jit.status and jit.status()
  local origTri = love.math.triangulate
  local testC = lg.newCanvas(128, 64, { msaa = 0, dpiscale = 1 })
  local deltas = { 0, 0, 0 }
  local triCalls = 0

  local ok, err = pcall(function()
    -- 1. Strict 4-language i18n check (reads raw JSON directly to prevent silent fallback)
    local langs = { "pt-BR", "en", "es", "fr" }
    local keys = {
      "match.boss2.pillarBroken",
      "match.boss2.seismicCollapse",
      "match.boss2.orbitalsRegen",
      "match.boss2.thermalVentBuff",
      "match.boss2.criticalFusion",
    }
    local baseCount = i18n.getKeyCount("pt-BR")
    for li = 1, #langs do
      local lang = langs[li]
      local raw = love.filesystem.read("assets/data/i18n_" .. lang .. ".json")
      assert(raw ~= nil, "Missing raw i18n catalog for " .. lang)
      local tbl = json.decode(raw)
      assert(i18n.getKeyCount(lang) == baseCount, "i18n key count mismatch for " .. lang)
      i18n.setLanguage(lang)
      for ki = 1, #keys do
        local k = keys[ki]
        local rawVal = tbl[k]
        assert(type(rawVal) == "string" and #rawVal > 0, "Missing key " .. k .. " in raw " .. lang)
        assert(i18n.t(k) == rawVal, "i18n.t mismatch for " .. k .. " in " .. lang)
      end
    end
    i18n.setLanguage(prevLang)

    -- 2. Pre-allocate full Boss 2 combat scene (zero per-frame allocs in test harness)
    local b = {
      bossId = 2, x = 0, y = 0, radius = 48, hp = 32000, maxHp = 108000, facing = -1,
      aimAngle = 0.25, actionState = "WINDUP_PILLARS", actionTimer = 20, maxActionTimer = 42,
      surgeInnerR = 110, surgeOuterR = 195,
    }
    am.init(b, nil)
    b.pillars = {
      { x = -140, y = -10, radius = 28, hp = 1800, maxHp = 1800, life = 600, eruptTimer = 8, eruptMaxTimer = 16, riseProg = 0.5, seed = 1.1 },
      { x = -40,  y = 10,  radius = 28, hp = 1080, maxHp = 1800, life = 600, riseProg = 1.0, resonateTimer = 40, seed = 2.4 },
      { x = 60,   y = 0,   radius = 28, hp = 540,  maxHp = 1800, life = 70,  riseProg = 1.0, resonateTimer = 30, seed = 3.7 },
      { x = 150,  y = 15,  radius = 28, hp = 1400, maxHp = 1800, life = 500, riseProg = 1.0, hitFlash = 4, seed = 4.9 },
    }
    b.pendingPillars = { { x = 40, y = -45 } }
    am.spawnPillarRemain(b, -80, 50, 28, true, false, true, 0.7)
    am.spawnPillarRemain(b, 85, -35, 28, true, true, false, 2.3)
    b.thermalVents = {
      { x = -120, y = 50, radius = 32, life = 500, maxLife = 660, active = true, pulsePhase = 0.4, _nearPlayer = false },
      { x = 0,    y = 65, radius = 32, life = 95,  maxLife = 660, active = true, pulsePhase = 1.2, _nearPlayer = true },
      { x = 120,  y = 50, radius = 32, life = 22,  maxLife = 660, active = true, pulsePhase = 2.0, _nearPlayer = false },
    }
    b.meltTrail = {
      { x = -90, y = -35, r = 24, life = 70, maxLife = 78 },
      { x = -20, y = -40, r = 22, life = 36, maxLife = 78 },
      { x = 55,  y = -32, r = 20, life = 14, maxLife = 78 },
    }
    b.orbitals = {
      { active = true, angle = 0.2, dist = 114, radius = 17, hp = 6200, maxHp = 6200, chargeGlow = 0.0, hitFlash = 0 },
      { active = true, angle = 1.7, dist = 114, radius = 17, hp = 4030, maxHp = 6200, chargeGlow = 0.0, hitFlash = 0 },
      { active = true, angle = 3.3, dist = 114, radius = 17, hp = 2170, maxHp = 6200, chargeGlow = 0.85, hitFlash = 0 },
      { active = true, angle = 4.9, dist = 114, radius = 17, hp = 5000, maxHp = 6200, chargeGlow = 0.12, hitFlash = 3 },
    }

    local slagWalk = {
      dead = false, x = -110, y = 20, radius = 16, facing = 1, seed = 0.8, slagVariant = 1,
      slagState = "CHASE", slagFuse = 0, slagFuseMax = 28, hitFlash = 0,
    }
    local slagIgnite = {
      dead = false, x = 115, y = 25, radius = 16, facing = -1, seed = 2.1, slagVariant = 2,
      slagState = "IGNITE", slagFuse = 6, slagFuseMax = 28, hitFlash = 3,
    }
    local slagDead = {
      x = 15, y = 45, radius = 16, facing = 1, seed = 1.4, slagVariant = 3,
    }

    groundCracks.clearBasaltScars()
    groundCracks.addBasaltScar(-60, 40, 48, false, 1.3)
    groundCracks.addBasaltScar(70, -25, 42, true, 2.9)

    local mockWorld = {
      currentBoss = b,
      acidPuddles = {
        { x = -70, y = 28, radius = 38, life = 220, maxLife = 240, isMonolithLava = true, isFire = true, isEnemy = true, seed = 1.7 },
        { x = 75,  y = 18, radius = 32, life = 70,  maxLife = 240, isMonolithLava = true, isFire = true, isEnemy = true, seed = 4.3 },
      },
      bossTelegraphs = {
        { type = "FALLING_ROCK", x = -100, y = -20, radius = 44, timer = 40, maxTimer = 60, seed = 0.9 },
        { type = "FALLING_ROCK", x = 95,   y = -15, radius = 46, timer = 10, maxTimer = 60, seed = 3.2 },
        { type = "FISSURE_NODE", originX = -60, originY = 20, x = 20, y = 25, radius = 30, timer = 8, maxTimer = 45, nodeIndex = 2 },
      },
      bossProjectiles = {
        { type = "MONOLITH_ORB", x = -40, y = -20, vx = 3.2, vy = 1.1, radius = 12, life = 180, maxLife = 240, isP3 = false },
        { type = "MONOLITH_ORB", x = 45,  y = 12,  vx = -2.6, vy = 1.8, radius = 12, life = 110, maxLife = 240, isP3 = true },
      },
      enemyBullets = {
        { kind = "BASALT_LANCE", bulletType = "BASALT_LANCE", x = 30, y = -40, vx = 5.0, vy = 1.5, radius = 6.0, bossId = 2 },
        { kind = "BASALT_LANCE", bulletType = "BASALT_LANCE", x = -55, y = 30, vx = -4.2, vy = -2.0, radius = 6.0, bossId = 2 },
        { kind = "OBSIDIAN_SHARD", bulletType = "OBSIDIAN_SHARD", x = 50, y = 30, vx = -4.0, vy = 2.5, radius = 6.5, spinSpeed = 0.16, fromPillarShard = true, bossId = 2 },
        { kind = "OBSIDIAN_SHARD", bulletType = "OBSIDIAN_SHARD", x = -25, y = -45, vx = 3.5, vy = -2.8, radius = 6.5, spinSpeed = -0.16, fromPillarShard = true, bossId = 2 },
      },
      bossShockwaves = {},
      persistentAreas = {},
      telegraphZones = {},
      voidVortices = {},
      shockwaves = {},
      bullets = {},
    }

    local actionStates = { "WINDUP_PILLARS", "WINDUP_CLAP", "PROPAGATING_SURGE" }
    local function drawAll(f)
      local isP3 = (f % 2 == 0)
      local isEnraged = (f % 3 ~= 0)
      local bob = sin(f * 0.11) * 3.0
      b.actionState = actionStates[(f % 3) + 1]
      b.actionTimer = 10 + (f % 28)
      slagIgnite.slagFuse = 2 + (f % 24)
      slagIgnite.hitFlash = (f % 5 == 0) and 3 or 0
      b.orbitals[4].hitFlash = (f % 6 == 0) and 3 or 0

      M.drawBasaltPillars(b, f, isEnraged, isP3, 1.0)
      M.drawPillarResonanceRings(b, f, 1.0)
      M.drawThermalVents(b, f, 1.0)
      M.drawPillarShadowSilhouettes(b, 0.54, 0.38, 1.0)
      wfx.drawMeltTrail(b, f)
      wfx.drawTelegraphsAndZones(b, f)
      wfx.drawLitocistos(b, bob, f, isEnraged, isP3)
      slagRen.draw(slagWalk, f, 1.0)
      slagRen.draw(slagIgnite, f, 1.0)
      slagRen.drawDying(slagDead, (f % 30) / 30, 1.0)
      groundCracks.drawBasaltScars(-300, 300, -200, 200)
      hazRen.drawGroundHazards(mockWorld, f, nil)
      hazRen.drawProjectiles(mockWorld, f, nil)
    end

    -- Warmup 6 frames per quality mode (detach testC around setVisualQuality to avoid onChangeCb conflict)
    local modes = { "low", "medium", "high" }
    for mi = 1, #modes do
      lg.setCanvas()
      graphicsQuality.setVisualQuality(modes[mi])
      lg.setCanvas({ testC, stencil = true })
      lg.clear(0, 0, 0, 1)
      lg.origin()
      lg.translate(64, 32)
      vg.reset()
      for f = 1, 6 do
        drawAll(f)
      end
    end

    -- Measure 80 continuous frames per mode (240 total across low/medium/high) with GC stopped & JIT flushed
    love.math.triangulate = function(...)
      triCalls = triCalls + 1
      return origTri(...)
    end
    if jit and jit.off then jit.off(); jit.flush() end
    for mi = 1, #modes do
      lg.setCanvas()
      graphicsQuality.setVisualQuality(modes[mi])
      lg.setCanvas({ testC, stencil = true })
      lg.clear(0, 0, 0, 1)
      lg.origin()
      lg.translate(64, 32)
      vg.reset()
      collectgarbage("collect"); collectgarbage("collect")
      collectgarbage("stop")
      drawAll(0)
      local mem0 = collectgarbage("count")
      for f = 1, 80 do
        drawAll(f)
      end
      deltas[mi] = collectgarbage("count") - mem0
      collectgarbage("restart")
    end
    love.math.triangulate = origTri
    if prevJit and jit and jit.on then
      jit.on()
      -- Re-warm hot LuaJIT traces after jit.flush() so startup QA frames stay >= 120 FPS
      lg.setCanvas()
      graphicsQuality.setVisualQuality("high")
      lg.setCanvas({ testC, stencil = true })
      lg.clear(0, 0, 0, 1)
      lg.origin()
      lg.translate(64, 32)
      vg.reset()
      for f = 1, 4 do
        drawAll(f)
      end
      vg.reset()
    end

    assert(triCalls == 0, "Boss 2 Fase 7 certification triggered triangulate " .. tostring(triCalls) .. " times")
    for mi = 1, #modes do
      assert(deltas[mi] <= 0.5, string.format("Boss 2 Fase 7 zero-GC drift too high in %s: %.2fKB", modes[mi], deltas[mi]))
    end
    print(string.format("[UNIT BOSS2 FASE7 CERT] OK 240f low=%.2fKB med=%.2fKB high=%.2fKB tri=%d i18n=4x5", deltas[1], deltas[2], deltas[3], triCalls))
  end)

  love.math.triangulate = origTri
  collectgarbage("restart")
  if prevJit and jit and jit.on then jit.on() end
  lg.setShader()
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  lg.origin()
  vg.reset()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  if testC then
    local syncImg = testC:newImageData()
    syncImg:release()
    testC:release()
  end
  graphicsQuality.setVisualQuality(prevQ)
  i18n.setLanguage(prevLang)
  groundCracks.clearBasaltScars()
  collectgarbage("collect")
  if not ok then error(err, 2) end
  return true
end

return M
