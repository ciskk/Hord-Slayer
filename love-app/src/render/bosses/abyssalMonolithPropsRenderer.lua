-- Boss 2: Ignis Lithos, o Monólito Abissal — Props Renderer (Basalt Pillars, Pending Pillars, Pillar Remains & Thermal Vents)
-- Zero-GC, strictly convex primitives, zero love.math.triangulate calls.
-- Phase 1: architectural extraction (world-space draw, Y-sorting, silhouette shadows, remains pool).

local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local mats = require("src.render.bosses.abyssalMonolithMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local PI = math.pi
local TAU = PI * 2

local SHARED = mats.SHARED
local clamp01 = mats.clamp01
local setRad = mats.setRad
local selectPalette = mats.selectPalette
local drawBeveledObsidianSlab = mats.drawBeveledObsidianSlab
local drawGoldPyramidStud = mats.drawGoldPyramidStud
local drawCircuitPolyline = mats.drawCircuitPolyline

local function strokeDashedCircle(cx, cy, r, dashCount, duty)
  local step = TAU / dashCount
  local span = step * duty
  vg.beginPath()
  for i = 0, dashCount - 1 do
    local a0 = i * step
    local am = a0 + span * 0.5
    local a1 = a0 + span
    vg.moveTo(cx + cos(a0) * r, cy + sin(a0) * r)
    vg.lineTo(cx + cos(am) * r, cy + sin(am) * r)
    vg.lineTo(cx + cos(a1) * r, cy + sin(a1) * r)
  end
  vg.stroke()
end

local POLY_PIL_L = mats.POLY.PIL_L
local POLY_PIL_R = mats.POLY.PIL_R
local POLY_PIL_CAP = mats.POLY.PIL_CAP

local POLY_PIL_FACET = { 0, 0, 0, 0, 0, 0, 0, 0 }
local CIRC_PIL_L = { 0, 0, 0, 0, 0, 0, 0, 0 }
local CIRC_PIL_R = { 0, 0, 0, 0, 0, 0, 0, 0 }
local REM_POLY = { 0, 0, 0, 0, 0, 0, 0, 0 }
local SIL_QUAD = { 0, 0, 0, 0, 0, 0, 0, 0 }
local SIL_CAP = { 0, 0, 0, 0, 0, 0, 0, 0 }

-- ============================================================================
-- 1. Pending Pillars (WINDUP_PILLARS ground telegraphs, world-space)
-- ============================================================================
function M.drawPendingPillars(boss, _fc, isEnraged, isP3, mobAlpha)
  if not boss or boss.actionState ~= "WINDUP_PILLARS" then return end
  local pending = boss.pendingPillars
  if not pending or #pending == 0 then return end
  local aMul = mobAlpha or 1.0
  if aMul <= 0.005 then return end

  local pal = selectPalette(false, isEnraged, isP3)
  local maxT = max(1, boss.maxActionTimer or 42)
  local prog = clamp01(1 - ((boss.actionTimer or 0) / maxT))

  vg.push()
  vg.mulAlpha(aMul)
  for i = 1, #pending do
    local pt = pending[i]
    local px, py = pt.x or 0, pt.y or 0
    vg.setFillColor(20 / 255, 10 / 255, 8 / 255, 0.40)
    vg.fillCircle(px, py, 32, 24)
    vg.setFillColor(230 / 255, 108 / 255, 28 / 255, 0.16 + prog * 0.28)
    vg.fillCircle(px, py, max(4, 30 * prog), 24)
    vg.setStrokeColor(prog > 0.78 and "#fff6cc" or "#f39c12")
    vg.setLineWidth(2.2)
    strokeDashedCircle(px, py, 32, 14, 0.57)

    local h = 16 * prog
    vg.setFillColor(pal.obsMid)
    vg.beginPath()
    vg.moveTo(px - 10, py + 4); vg.lineTo(px, py - h); vg.lineTo(px, py + 4)
    vg.closePath()
    vg.fill()
    vg.setFillColor(pal.obsDark)
    vg.beginPath()
    vg.moveTo(px, py - h); vg.lineTo(px + 10, py + 4); vg.lineTo(px, py + 4)
    vg.closePath()
    vg.fill()
    vg.beginPath()
    vg.moveTo(px - 10, py + 4); vg.lineTo(px, py - h); vg.lineTo(px + 10, py + 4)
    vg.closePath()
    vg.setStrokeColor(pal.obsInk); vg.setLineWidth(2.0); vg.stroke()
    vg.setStrokeColor(pal.goldMid); vg.setLineWidth(1.2); vg.stroke()
  end
  vg.pop()
end

-- ============================================================================
-- 2. Residual Pillar Remains (Zero-GC pool rendered on ground layer)
--    Phase 1 placeholder convex stump & shards; full art pass in Phase 2.
-- ============================================================================
function M.drawPillarRemain(rem, _fc, mobAlpha)
  if not rem or not rem.active or (rem.life or 0) <= 0 then return end
  local fade = clamp01((rem.life or 0) / 45)
  local aMul = (mobAlpha or 1.0) * fade
  if aMul <= 0.008 then return end

  local rx, ry = rem.x or 0, rem.y or 0
  local r = rem.radius or 28
  local pal = selectPalette(false, rem.isP2, rem.isP3)

  vg.push()
  vg.mulAlpha(aMul)
  vg.setLineJoin("bevel")

  vg.setFillColor(12 / 255, 8 / 255, 16 / 255, 0.44)
  vg.fillEllipse(rx, ry + 8, r * 1.12, r * 0.46, 0, 14)

  -- Fractured low base stump (strictly convex quad)
  REM_POLY[1], REM_POLY[2] = rx - r * 0.62, ry + 6
  REM_POLY[3], REM_POLY[4] = rx - r * 0.44, ry - 7
  REM_POLY[5], REM_POLY[6] = rx + r * 0.36, ry - 5
  REM_POLY[7], REM_POLY[8] = rx + r * 0.56, ry + 7
  drawBeveledObsidianSlab(REM_POLY, 8, pal.obsDark, 0, 0, 0, 0, pal, 1.1, nil, 0, 3, 5, nil, nil, 0)

  -- 3 scattered basal shards (convex quads)
  for s = 1, 3 do
    local ang = (rem.seed or 0) + s * 2.09
    local dx = math.cos(ang) * (r * 0.92)
    local dy = 6 + sin(ang) * (r * 0.34)
    local sw = (s == 1) and 6.5 or 5.0
    local sh = (s == 2) and 4.2 or 3.4
    REM_POLY[1], REM_POLY[2] = rx + dx - sw, ry + dy + 1
    REM_POLY[3], REM_POLY[4] = rx + dx - sw * 0.3, ry + dy - sh
    REM_POLY[5], REM_POLY[6] = rx + dx + sw * 0.8, ry + dy - sh * 0.3
    REM_POLY[7], REM_POLY[8] = rx + dx + sw * 0.5, ry + dy + sh * 0.7
    vg.setFillColor((s == 1) and pal.obsLit or pal.obsMid)
    vg.beginPath()
    vg.moveTo(REM_POLY[1], REM_POLY[2])
    vg.lineTo(REM_POLY[3], REM_POLY[4])
    vg.lineTo(REM_POLY[5], REM_POLY[6])
    vg.lineTo(REM_POLY[7], REM_POLY[8])
    vg.closePath()
    vg.fill()
    vg.setStrokeColor(pal.obsInk)
    vg.setLineWidth(1.1)
    vg.stroke()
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
-- 3. Destructible Basalt Pillar (Single entity, world-space)
--    Phase 1: preserves current geometry while skipping heavy black ellipse
--    under High silhouette shadow mode and enabling Y-sorting.
-- ============================================================================
local function drawSingleResonanceRing(pil, fc)
  local resT = pil and (pil.resonateTimer or 0) or 0
  if resT <= 0 then return end
  local px, py = pil.x or 0, pil.y or 0
  local seed = pil.seed or 0
  local pulse = 0.70 + 0.30 * sin(fc * 0.35 + seed)
  vg.setFillColor(243 / 255, 118 / 255, 24 / 255, 0.14 * pulse)
  vg.fillCircle(px, py, 115, 36)
  vg.setStrokeColor(1.0, 212 / 255, 102 / 255, 0.85 * pulse)
  vg.setLineWidth(2.4)
  strokeDashedCircle(px, py, 115, 36, 0.57)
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
  vg.push()
  vg.mulAlpha(aMul)
  for i = 1, #pillars do
    drawSingleResonanceRing(pillars[i], fc)
  end
  vg.pop()
end

function M.drawBasaltPillar(pil, boss, fc, isEnraged, isP3, mobAlpha)
  if not pil then return end
  local aMul = mobAlpha or 1.0
  if aMul <= 0.005 then return end

  local pal = selectPalette(false, isEnraged, isP3)
  local px, py = pil.x or 0, pil.y or 0
  local r = pil.radius or 28
  local rise = clamp01(pil.riseProg or 1.0)
  local h = 54 * rise
  local resT = pil.resonateTimer or 0
  local hpPct = clamp01((pil.hp or 1800) / max(1, pil.maxHp or 1800))
  local lifeLeft = pil.life or 720
  local isFlashing = (pil.hitFlash or 0) > 0
  local warnBlink = (lifeLeft < 150) and (sin(fc * 0.42) > 0)
  local useSilhouette = (graphicsQuality.getShadowMode() == "silhouette")

  vg.push()
  vg.mulAlpha(aMul)

  -- Resonance danger ring during EPICENTER_SURGE P2/P3 (drawn on ground layer when interleaved)
  if resT > 0 and not (boss and boss._worldInterleaved) then
    drawSingleResonanceRing(pil, fc)
  end

  -- Ground contact shadow (tight AO in silhouette mode to avoid double black shadow)
  if useSilhouette then
    vg.setFillColor(0, 0, 0, 0.24)
    vg.fillEllipse(px, py + 11, r * 0.88, r * 0.34, 0, 18)
  else
    vg.setFillColor(0, 0, 0, 0.62)
    vg.fillEllipse(px, py + 12, r * 1.15, r * 0.46, 0, 22)
  end

  -- Durability ring on ground base (redesigned in Phase 2)
  if hpPct > 0.01 then
    vg.setStrokeColor(warnBlink and "#ff4757" or ((resT > 0) and "#fff6cc" or "#e3bc68"))
    vg.setLineWidth(2.2)
    vg.beginPath()
    vg.arc(px, py + 6, r + 4, -PI * 0.5, -PI * 0.5 + TAU * hpPct, false, 24)
    vg.stroke()
  end

  -- Sculpted 3D obsidian-plum obelisk column with gold trim & 45/90 deg circuits
  if isFlashing then
    vg.setFillColor("#fff2c6")
    vg.setStrokeColor("#ff9f43")
    vg.setLineWidth(2.4)
    vg.beginPath()
    vg.moveTo(px - r * 0.76, py + 8); vg.lineTo(px - r * 0.68, py - h); vg.lineTo(px, py - h - 10)
    vg.lineTo(px + r * 0.68, py - h); vg.lineTo(px + r * 0.76, py + 8); vg.lineTo(px, py + 16)
    vg.closePath()
    vg.fill()
    vg.stroke()
  else
    local flashGold = (resT > 0) and 1 or 0
    POLY_PIL_L[1], POLY_PIL_L[2] = px - r * 0.76, py + 6
    POLY_PIL_L[3], POLY_PIL_L[4] = px - r * 0.66, py - h
    POLY_PIL_L[5], POLY_PIL_L[6] = px + 2,        py - h + 6
    POLY_PIL_L[7], POLY_PIL_L[8] = px + 2,        py + 14
    POLY_PIL_FACET[1], POLY_PIL_FACET[2] = px - r * 0.76, py + 6
    POLY_PIL_FACET[3], POLY_PIL_FACET[4] = px - r * 0.66, py - h
    POLY_PIL_FACET[5], POLY_PIL_FACET[6] = px - r * 0.28, py - h + 3
    POLY_PIL_FACET[7], POLY_PIL_FACET[8] = px - r * 0.36, py + 9
    drawBeveledObsidianSlab(POLY_PIL_L, 8, pal.obsMid, 0, 0, 0, 0, pal, 1.45, POLY_PIL_FACET, 8, 1, 3, nil, nil, flashGold)

    POLY_PIL_R[1], POLY_PIL_R[2] = px + 2,        py - h + 6
    POLY_PIL_R[3], POLY_PIL_R[4] = px + r * 0.68, py - h - 2
    POLY_PIL_R[5], POLY_PIL_R[6] = px + r * 0.76, py + 6
    POLY_PIL_R[7], POLY_PIL_R[8] = px + 2,        py + 14
    drawBeveledObsidianSlab(POLY_PIL_R, 8, pal.obsDark, 0, 0, 0, 0, pal, 1.35, nil, 0, nil, nil, nil, nil, flashGold)

    POLY_PIL_CAP[1], POLY_PIL_CAP[2] = px - r * 0.66, py - h
    POLY_PIL_CAP[3], POLY_PIL_CAP[4] = px - r * 0.22, py - h - 10
    POLY_PIL_CAP[5], POLY_PIL_CAP[6] = px + r * 0.34, py - h - 9
    POLY_PIL_CAP[7], POLY_PIL_CAP[8] = px + r * 0.68, py - h - 2
    POLY_PIL_CAP[9], POLY_PIL_CAP[10] = px + 2,       py - h + 6
    drawBeveledObsidianSlab(POLY_PIL_CAP, 10, (resT > 0) and pal.cavityWarm or pal.obsLit, 0, 0, 0, 0, pal, 1.40, nil, 0, 1, 3, nil, nil, flashGold)

    if rise > 0.25 then
      local isHot = (resT > 0) or isP3
      local circInt = (resT > 0) and 1.0 or (isP3 and 0.78 or (isEnraged and 0.62 or 0.42))
      local circW = (resT > 0) and (2.2 + sin(fc * 0.4) * 0.5) or 1.35
      CIRC_PIL_L[1], CIRC_PIL_L[2] = px - 5,  py + 8
      CIRC_PIL_L[3], CIRC_PIL_L[4] = px - 5,  py - h * 0.28
      CIRC_PIL_L[5], CIRC_PIL_L[6] = px - 10, py - h * 0.44
      CIRC_PIL_L[7], CIRC_PIL_L[8] = px - 10, py - h + 10
      drawCircuitPolyline(CIRC_PIL_L, 8, pal, circInt, circW, isHot)

      CIRC_PIL_R[1], CIRC_PIL_R[2] = px + 10, py + 7
      CIRC_PIL_R[3], CIRC_PIL_R[4] = px + 10, py - h * 0.34
      CIRC_PIL_R[5], CIRC_PIL_R[6] = px + 14, py - h * 0.50
      CIRC_PIL_R[7], CIRC_PIL_R[8] = px + 14, py - h + 11
      drawCircuitPolyline(CIRC_PIL_R, 8, pal, circInt, circW, isHot)
    end

    if rise > 0.35 then
      drawGoldPyramidStud(px + 1, py - h - 2.5, 3.2, pal, (resT > 0) and 1.0 or (isP3 and 0.6 or 0.2))
    end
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
-- 4. Thermal Vents (World-space; full visual redesign in Phase 3)
-- ============================================================================
function M.drawThermalVent(vent, fc, mobAlpha)
  if not vent or not vent.active then return end
  local aMul = mobAlpha or 1.0
  if aMul <= 0.005 then return end

  local vx, vy = vent.x or 0, vent.y or 0
  local pulse = sin(fc * 0.08 + (vent.pulsePhase or 0)) * 3
  local curR = max(4, (vent.radius or 32) + pulse)

  vg.push()
  vg.mulAlpha(aMul)
  vg.setFillGradient(setRad(SHARED.thermalVent, vx, vy, 4, vx, vy, curR))
  vg.fillCircle(vx, vy, curR, 28)
  vg.setFillGradient(nil)
  vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, max(0.15, min(1, 0.50 + pulse * 0.08)))
  vg.setLineWidth(2.0)
  strokeDashedCircle(vx, vy, curR * 0.85, 16, 0.55)
  vg.setFillColor("#15111c")
  vg.setStrokeColor("#0c0912")
  vg.setLineWidth(2.6)
  vg.beginPath()
  vg.moveTo(vx, vy - 12); vg.lineTo(vx + 7, vy - 2); vg.lineTo(vx, vy + 10); vg.lineTo(vx - 7, vy - 2)
  vg.closePath()
  vg.fill()
  vg.stroke()
  vg.setStrokeColor("#cfb067")
  vg.setLineWidth(1.4)
  vg.stroke()
  vg.setFillColor("#fff4b8")
  vg.fillCircle(vx, vy - 2, 3, 12)
  vg.pop()
end

function M.drawThermalVents(boss, fc, mobAlpha)
  if not boss then return end
  local vents = boss.thermalVents
  if not vents or #vents == 0 then return end
  for i = 1, #vents do
    local vent = vents[i]
    if vent and vent.active then
      M.drawThermalVent(vent, fc, mobAlpha)
    end
  end
end

-- ============================================================================
-- 5. Cast Oblique Shadow Silhouettes for shadowSystem.lua (Zero-GC, no shader)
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
      local px, py = pil.x or 0, (pil.y or 0) + 10
      local r = pil.radius or 28
      local rise = clamp01(pil.riseProg or 1.0)
      local h = 54 * rise
      local life = pil.life or 720
      local fade = (life < 90) and clamp01(life / 90) or 1.0
      local hwBase = r * 0.72
      local hwTop = r * 0.64
      local tx = px + h * sk
      local ty = py + h * fy

      lg.setColor(1, 1, 1, a * fade)
      -- Ground base footprint
      lg.ellipse("fill", px, py, r * 0.88, r * 0.36, 14)

      if h > 2 then
        -- Cast column shaft matching oblique light vector (+skewX, +flatY)
        SIL_QUAD[1], SIL_QUAD[2] = px - hwBase, py - 1
        SIL_QUAD[3], SIL_QUAD[4] = px + hwBase, py - 1
        SIL_QUAD[5], SIL_QUAD[6] = tx + hwTop,  ty
        SIL_QUAD[7], SIL_QUAD[8] = tx - hwTop,  ty
        lg.polygon("fill", SIL_QUAD)

        -- Oblique cap tip wedge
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
-- 6. Self-Contained Unit Test (Zero-GC, tri == 0, Pool, Collision, vg balance)
-- ============================================================================
function M.runUnitTest()
  local lg = love.graphics
  local am = require("src.entities.bosses.abyssalMonolith")
  local wfx = require("src.render.bosses.abyssalMonolithWorldFx")
  local prevC = lg.getCanvas()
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

    -- Test render, wrappers, shadow silhouettes, vg balance & tri == 0
    am.spawnPillarRemain(b, -80, 30, 28, true, false, true, 0.7)
    b.actionState = "WINDUP_PILLARS"; b.actionTimer = 20; b.maxActionTimer = 42
    b.pendingPillars = { { x = 40, y = -40 } }
    b.thermalVents = { { x = -120, y = 50, radius = 32, life = 500, maxLife = 660, active = true, pulsePhase = 0.4 } }

    lg.setCanvas({ testC, stencil = true })
    lg.clear(0, 0, 0, 1)
    lg.origin()
    lg.translate(256, 128)
    vg.reset()
    vg.setAlpha(0.75)

    -- Warmup
    M.drawBasaltPillars(b, 45, true, false, 1.0)
    M.drawThermalVents(b, 45, 1.0)
    wfx.drawBasaltPillars({ x = 50, y = 20, pillars = b.pillars, pillarRemains = b.pillarRemains, pendingPillars = b.pendingPillars, actionState = "WINDUP_PILLARS", actionTimer = 20, maxActionTimer = 42 }, 45, true, false)
    wfx.drawThermalVents({ x = 50, y = 20, thermalVents = b.thermalVents }, 45)
    M.drawPillarShadowSilhouettes(b, 0.54, 0.38, 1.0)

    local tx, ty = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx - 10) < 1e-4 and math.abs(ty - 20) < 1e-4, "vg stack unbalanced in abyssalMonolithPropsRenderer")

    -- Zero-GC & zero-triangulate check over 60 frames (steady-state, GC stopped)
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
    -- Warm 1 frame before measuring steady-state delta
    M.drawBasaltPillars(b, 0, true, false, 1.0)
    M.drawThermalVents(b, 0, 1.0)
    M.drawPillarShadowSilhouettes(b, 0.54, 0.38, 1.0)
    local mem0 = collectgarbage("count")
    for f = 1, 60 do
      M.drawBasaltPillars(b, f, true, false, 1.0)
      M.drawThermalVents(b, f, 1.0)
      M.drawPillarShadowSilhouettes(b, 0.54, 0.38, 1.0)
    end
    local deltaKb = collectgarbage("count") - mem0
    collectgarbage("restart")
    love.math.triangulate = origTri
    if prevJit and jit and jit.on then jit.on() end
    assert(triCalls == 0, "abyssalMonolithPropsRenderer must trigger 0 triangulate calls, got " .. tostring(triCalls))
    assert(deltaKb <= 0.5, "abyssalMonolithPropsRenderer zero-GC drift too high: " .. string.format("%.2fKB", deltaKb))
    print(string.format("[UNIT BOSS2 PROPS FASE1] OK delta=%.2fKB tri=%d", deltaKb, triCalls))
  end)

  vg.reset()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  testC:release()
  if not ok then error(err, 2) end
  return true
end

return M
