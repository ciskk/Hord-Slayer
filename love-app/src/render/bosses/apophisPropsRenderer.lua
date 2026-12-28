-- Boss 5: Apófis, o Devorador das Dunas — Props Renderer (Chitinous Eggs; reusable for Sandstone Outcrops)
-- Zero-GC, strictly convex primitives, zero love.math.triangulate calls.

local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local mats = require("src.render.bosses.apophisMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local PI = math.pi
local TAU = PI * 2

local P1 = mats.PALS.p1
local P2 = mats.PALS.p2
local PSTAG = mats.PALS.stagger
local clamp01 = mats.clamp01
local tracePolyN = mats.tracePolyN

-- Pre-allocated strictly convex polygon scratch buffers (zero-GC)
local QUAD = { 0, 0, 0, 0, 0, 0, 0, 0 }
local OCT  = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }

-- Pre-compiled gradients (never allocate inside draw!)
local SHADOW_STOPS = vg.compileStops({
  { 0.00, "rgba(18, 9, 4, 0.56)" },
  { 0.62, "rgba(28, 14, 7, 0.28)" },
  { 1.00, "rgba(18, 9, 4, 0)" },
})
local EGG_F1_GLOW_STOPS = vg.compileStops({
  { 0.00, "rgba(255, 224, 132, 0.55)" },
  { 0.55, "rgba(232, 168, 64, 0.20)" },
  { 1.00, "rgba(232, 168, 64, 0)" },
})
local EGG_F2_GLOW_STOPS = vg.compileStops({
  { 0.00, "rgba(180, 255, 192, 0.62)" },
  { 0.55, "rgba(68, 240, 92, 0.24)" },
  { 1.00, "rgba(68, 240, 92, 0)" },
})

local RAD_SCRATCH = {
  type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
  stopCount = 0, stops = nil, colors = nil, stopsId = 0,
}

local function setRad(stops, x, y, r0, r1)
  RAD_SCRATCH.x0, RAD_SCRATCH.y0 = x, y
  RAD_SCRATCH.x1, RAD_SCRATCH.y1 = x, y
  RAD_SCRATCH.r0 = max(0, r0)
  RAD_SCRATCH.r1 = max(0.001, r1)
  RAD_SCRATCH.stopCount = stops.stopCount
  RAD_SCRATCH.stops = stops.stops
  RAD_SCRATCH.colors = stops.colors
  RAD_SCRATCH.stopsId = stops.stopsId
  return RAD_SCRATCH
end

local function drawCountdownRing(cx, cy, rx, ry, progress, isP2, urgent, fc, detail)
  local segs = detail and 24 or 16
  local baseCol = isP2 and P2.emeraldBright or P1.trimLit
  local hotCol = isP2 and P2.emeraldCore or PSTAG.crackCore
  local pulse = urgent and (0.72 + 0.28 * sin(fc * 0.42)) or 0.78

  -- Dark ink bed ring
  vg.setStrokeColor("#140b07", 0.52)
  vg.setLineWidth(3.6)
  vg.beginPath()
  for i = 0, segs do
    local a = (i / segs) * TAU
    local px, py = cx + cos(a) * rx, cy + sin(a) * ry
    if i == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
  vg.closePath()
  vg.stroke()

  -- Filling countdown arc starting at top (-PI/2)
  if progress > 0.01 then
    local arcSteps = max(2, math.floor(segs * progress + 0.5))
    local startA = -PI * 0.5
    local span = TAU * progress
    vg.setStrokeColor("#140b07", 0.85)
    vg.setLineWidth(4.0)
    vg.beginPath()
    for i = 0, arcSteps do
      local a = startA + (i / arcSteps) * span
      local px, py = cx + cos(a) * rx, cy + sin(a) * ry
      if i == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.stroke()
    vg.setStrokeColor(urgent and hotCol or baseCol, pulse)
    vg.setLineWidth(2.0)
    vg.stroke()
  end
end

function M.drawEgg(egg, fc, mobAlpha)
  if not egg or egg.dead or egg.eggResolved then return end
  local aMul = mobAlpha or 1.0
  if aMul <= 0.005 then return end

  local ex, ey = egg.x or 0, egg.y or 0
  local elev = max(0, egg.z or 0)
  local r = egg.radius or 18
  local isP2 = (egg.isPhase2 == true)
  local flying = (egg.eggState == "FLYING")
  local hitFlash = (egg.hitFlash or 0) > 0
  local seed = egg.seed or 0
  local detail = not graphicsQuality.isPerformance()
  local hatchMax = max(1, egg.hatchMaxTimer or 108)
  local hatchP = flying and 0 or clamp01(1 - (egg.hatchTimer or hatchMax) / hatchMax)
  local urgent = (not flying) and (hatchP >= 0.65)
  local urgT = urgent and clamp01((hatchP - 0.65) / 0.35) or 0

  vg.push()
  vg.mulAlpha(aMul)

  -- 1. Ground contact shadow (shrinks softly with parabolic height)
  local shSc = max(0.42, 1.0 - elev / 170)
  local shRx = r * 1.18 * shSc
  local shRy = r * 0.56 * shSc
  vg.setFillGradient(setRad(SHADOW_STOPS, ex, ey + 6, 2, max(6, shRx)))
  vg.fillEllipse(ex, ey + 6, shRx, shRy, 0, detail and 16 or 10)
  vg.setFillGradient(nil)

  -- 2. Ground countdown ring (landed eggs only)
  if not flying then
    drawCountdownRing(ex, ey + 4, r * 1.52, r * 0.90, hatchP, isP2, urgent, fc, detail)
  end

  -- 3. Cocoon body transform (organic pulse + rapid trembling in final 35%)
  local pulseRate = urgent and 0.48 or 0.16
  local pulse = sin(fc * pulseRate + seed)
  local shakeX = urgent and (sin(fc * 1.45 + seed * 1.9) * (1.2 + urgT * 2.4)) or 0
  local shakeY = urgent and (cos(fc * 1.72 + seed * 1.3) * (0.6 + urgT * 1.0)) or 0
  local scX = 1.0 + pulse * (urgent and 0.08 or 0.04)
  local scY = 1.0 - pulse * (urgent and 0.07 or 0.035)
  local by = ey - elev + shakeY
  local bx = ex + shakeX

  -- Subtle glowing aura underneath cracks during final 35% (skipped in hitFlash & low)
  if not hitFlash and urgent and detail then
    local gR = r * (1.55 + urgT * 0.45)
    vg.setFillGradient(setRad(isP2 and EGG_F2_GLOW_STOPS or EGG_F1_GLOW_STOPS, bx, by - r * 0.12, 2, gR))
    vg.fillEllipse(bx, by - r * 0.12, gR, gR * 0.88, 0, 14)
    vg.setFillGradient(nil)
  end

  vg.push()
  vg.translate(bx, by)
  if flying then
    local spin = ((egg.flightTimer or 0) * 0.14) + seed
    vg.rotate(spin * 0.25)
  end
  vg.scale(scX, scY)
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  -- Strictly convex CW octagon cocoon silhouette
  local w = r * 0.90
  local hTop = -r * 1.18
  local hBot = r * 0.44
  OCT[1],  OCT[2]  = -w * 0.44, hTop * 0.94
  OCT[3],  OCT[4]  =  w * 0.44, hTop * 0.94
  OCT[5],  OCT[6]  =  w * 0.96, hTop * 0.36
  OCT[7],  OCT[8]  =  w * 1.00,  r * 0.08
  OCT[9],  OCT[10] =  w * 0.72, hBot
  OCT[11], OCT[12] = -w * 0.72, hBot
  OCT[13], OCT[14] = -w * 1.00,  r * 0.08
  OCT[15], OCT[16] = -w * 0.96, hTop * 0.36

  vg.setFillColor(hitFlash and "#ffffff" or (isP2 and P2.bodyBase or P1.mid))
  tracePolyN(OCT, 16); vg.fill()

  if not hitFlash then
    -- Sunlit upper chitin dome
    QUAD[1], QUAD[2] = -w * 0.42, hTop * 0.92
    QUAD[3], QUAD[4] =  w * 0.42, hTop * 0.92
    QUAD[5], QUAD[6] =  w * 0.90, hTop * 0.30
    QUAD[7], QUAD[8] = -w * 0.90, hTop * 0.30
    vg.setFillColor(isP2 and P2.bodyLit or P1.lit)
    tracePolyN(QUAD, 8); vg.fill()

    -- Deep underside shade band
    QUAD[1], QUAD[2] = -w * 0.96, r * 0.06
    QUAD[3], QUAD[4] =  w * 0.96, r * 0.06
    QUAD[5], QUAD[6] =  w * 0.70, hBot
    QUAD[7], QUAD[8] = -w * 0.70, hBot
    vg.setFillColor(isP2 and P2.bellyDark or P1.bellyDark)
    tracePolyN(QUAD, 8); vg.fill()

    -- Horizontal chitin armor segment rib + antique gold trim
    vg.setStrokeColor(isP2 and P2.trimMid or P1.trimLit, 0.90)
    vg.setLineWidth(detail and 2.1 or 1.6)
    vg.beginPath()
    vg.moveTo(-w * 0.92, -r * 0.16)
    vg.lineTo(0, -r * 0.02)
    vg.lineTo(w * 0.92, -r * 0.16)
    vg.stroke()

    if detail then
      vg.setStrokeColor(isP2 and P2.bodyRidge or P1.ridge, 0.78)
      vg.setLineWidth(1.25)
      vg.beginPath()
      vg.moveTo(-w * 0.56, hTop * 0.62)
      vg.lineTo(-w * 0.18, hTop * 0.78)
      vg.lineTo(w * 0.24, hTop * 0.72)
      vg.stroke()
    end

    -- Glowing fissure cracks scaling with hatch progress
    if hatchP > 0.12 then
      local cAlpha = 0.62 + 0.38 * urgT * (0.65 + 0.35 * sin(fc * 0.65 + seed))
      local cCol = isP2 and P2.emeraldBright or PSTAG.crack
      local coreCol = isP2 and P2.emeraldCore or PSTAG.crackCore
      vg.beginPath()
      vg.moveTo(0, hTop * 0.80)
      vg.lineTo(-w * 0.22, -r * 0.36)
      vg.lineTo(w * 0.10, -r * 0.04)
      if hatchP > 0.45 then
        vg.moveTo(-w * 0.22, -r * 0.36)
        vg.lineTo(-w * 0.66, -r * 0.14)
        vg.moveTo(w * 0.10, -r * 0.04)
        vg.lineTo(w * 0.58, -r * 0.32)
      end
      vg.setStrokeColor(isP2 and P2.ink or P1.ink, 0.92)
      vg.setLineWidth(3.2)
      vg.stroke()
      vg.setStrokeColor(cCol, cAlpha)
      vg.setLineWidth(1.8 + urgT * 0.8)
      vg.stroke()
      if detail and hatchP > 0.35 then
        vg.setStrokeColor(coreCol, cAlpha)
        vg.setLineWidth(0.85)
        vg.stroke()
      end
    end

    -- Apex crest clasp (bone nub for F1, antique gold/emerald pip for F2)
    QUAD[1], QUAD[2] = 0, hTop * 1.12
    QUAD[3], QUAD[4] = w * 0.22, hTop * 0.88
    QUAD[5], QUAD[6] = 0, hTop * 0.72
    QUAD[7], QUAD[8] = -w * 0.22, hTop * 0.88
    vg.setFillColor(isP2 and P2.trimLit or P1.spineLit)
    tracePolyN(QUAD, 8); vg.fill()
    vg.setStrokeColor(isP2 and P2.ink or P1.ink)
    vg.setLineWidth(1.4)
    tracePolyN(QUAD, 8); vg.stroke()
  end

  -- Final crisp outer comic-ink silhouette
  vg.setStrokeColor(hitFlash and "#ffffff" or (isP2 and P2.ink or P1.ink))
  vg.setLineWidth(2.1)
  tracePolyN(OCT, 16); vg.stroke()

  vg.pop()

  -- 4. Subtle damaged HP bar (only shown when player starts smashing the egg)
  if not flying and (egg.hp or 0) < (egg.maxHp or 1) and (egg.hp or 0) > 0 then
    local bw, bh = 32, 4
    local hbx, hby = ex - bw * 0.5, ey + r * 0.90 + 6
    local hpFrac = clamp01(egg.hp / max(1, egg.maxHp or 1))
    vg.setFillColor("#140b07", 0.90)
    vg.fillRect(hbx - 1, hby - 1, bw + 2, bh + 2)
    vg.setFillColor(isP2 and P2.emeraldBright or P1.trimLit, 0.95)
    vg.fillRect(hbx, hby, max(2, bw * hpFrac), bh)
  end

  vg.pop()
end

function M.drawEggs(boss, fc, mobAlpha)
  if not boss then return end
  local eggs = boss.activeEggs
  if not eggs or #eggs == 0 then return end
  for i = 1, #eggs do
    local egg = eggs[i]
    if egg and not egg.dead and not egg.eggResolved then
      M.drawEgg(egg, fc, mobAlpha)
    end
  end
end

-- ============================================================================
-- Sandstone Outcrops (SANDSTONE_OUTCROP) — Interactive Arena Cover & Stagger
-- ============================================================================
local RUBBLE_OFFS = {
  { dx = -24, dy =  6, w = 10, h = 5.5, r = -0.35 },
  { dx =  22, dy =  8, w = 11, h = 5.8, r =  0.28 },
  { dx = -12, dy = 15, w =  8, h = 4.6, r =  0.18 },
  { dx =  10, dy = 14, w =  9, h = 4.8, r = -0.22 },
}

function M.drawOutcrop(oc, fc, mobAlpha)
  if not oc or oc.dead then return end
  local aMul = mobAlpha or 1.0
  if (oc.life or 900) < 90 then
    aMul = aMul * clamp01((oc.life or 0) / 90)
  end
  if aMul <= 0.01 then return end

  local ox, oy = oc.x or 0, oc.y or 0
  local r = oc.radius or 28
  local isP2 = (oc.isPhase2 == true)
  local hits = oc.hitsTaken or 0
  local eruptMax = max(1, oc.eruptMaxTimer or 14)
  local eruptP = clamp01(1 - (oc.eruptTimer or 0) / eruptMax)
  local rise = (eruptP < 1) and (1 - (1 - eruptP) * (1 - eruptP) * (1 - eruptP)) or 1.0
  local detail = not graphicsQuality.isPerformance()
  local h = (r * 2.25) * rise
  local baseW = r * 0.96
  local topW = r * 0.62
  local lean = sin(oc.seed or 0) * 3.5

  vg.push()
  vg.mulAlpha(aMul)
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  -- 1. Cast ground shadow angled toward lower-right
  local shRx = r * (1.28 + 0.16 * rise)
  local shRy = r * 0.56
  vg.setFillGradient(setRad(SHADOW_STOPS, ox + 10 * rise, oy + 7, 2, max(8, shRx)))
  vg.fillEllipse(ox + 10 * rise, oy + 7, shRx, shRy, 0.08, detail and 18 or 12)
  vg.setFillGradient(nil)

  -- 2. Base rubble slabs encircling pillar foot
  for i = 1, #RUBBLE_OFFS do
    local rb = RUBBLE_OFFS[i]
    vg.push()
    vg.translate(ox + rb.dx, oy + rb.dy)
    vg.rotate(rb.r)
    QUAD[1], QUAD[2] = -rb.w * 0.5, -rb.h * 0.4
    QUAD[3], QUAD[4] =  rb.w * 0.5, -rb.h * 0.5
    QUAD[5], QUAD[6] =  rb.w * 0.55, rb.h * 0.5
    QUAD[7], QUAD[8] = -rb.w * 0.48, rb.h * 0.45
    vg.setFillColor((i % 2 == 0) and P1.bellyMid or P1.shade)
    tracePolyN(QUAD, 8); vg.fill()
    vg.setStrokeColor(P1.ink, 0.92)
    vg.setLineWidth(1.3)
    tracePolyN(QUAD, 8); vg.stroke()
    vg.pop()
  end

  if h > 2 then
    -- 3. Faceted sandstone obelisk body (left sunlit, center mid, right umber shade — all convex quads)
    local bxL, byL = ox - baseW, oy + 4
    local bxM, byM = ox + lean * 0.35 - baseW * 0.08, oy + 10
    local bxR, byR = ox + baseW, oy + 4
    local txL, tyL = ox - topW + lean * 0.65, oy - h + 6
    local txM, tyM = ox + lean - topW * 0.08, oy - h + 12
    local txR, tyR = ox + topW + lean * 0.65, oy - h + 6
    local apexX, apexY = ox + lean, oy - h - 10 * rise

    -- Left sunlit ochre face
    QUAD[1], QUAD[2] = bxL, byL
    QUAD[3], QUAD[4] = txL, tyL
    QUAD[5], QUAD[6] = txM, tyM
    QUAD[7], QUAD[8] = bxM, byM
    vg.setFillColor(P1.lit)
    tracePolyN(QUAD, 8); vg.fill()

    -- Right shaded umber face
    QUAD[1], QUAD[2] = bxM, byM
    QUAD[3], QUAD[4] = txM, tyM
    QUAD[5], QUAD[6] = txR, tyR
    QUAD[7], QUAD[8] = bxR, byR
    vg.setFillColor(P1.shade)
    tracePolyN(QUAD, 8); vg.fill()

    -- Deep side shadow wedge along far right edge
    if detail then
      QUAD[1], QUAD[2] = bxM + (bxR - bxM) * 0.42, byM + (byR - byM) * 0.42
      QUAD[3], QUAD[4] = txM + (txR - txM) * 0.42, tyM + (tyR - tyM) * 0.42
      QUAD[5], QUAD[6] = txR, tyR
      QUAD[7], QUAD[8] = bxR, byR
      vg.setFillColor(P1.bellyMid, 0.72)
      tracePolyN(QUAD, 8); vg.fill()
    end

    -- Top chamfered cap (convex quad)
    QUAD[1], QUAD[2] = txL, tyL
    QUAD[3], QUAD[4] = apexX, apexY
    QUAD[5], QUAD[6] = txR, tyR
    QUAD[7], QUAD[8] = txM, tyM
    vg.setFillColor(P1.ridge)
    tracePolyN(QUAD, 8); vg.fill()

    -- Subtle inner strata bands
    vg.setStrokeColor(P1.bellyDark, 0.42)
    vg.setLineWidth(1.2)
    vg.beginPath()
    vg.moveTo(bxL + (txL - bxL) * 0.36, byL + (tyL - byL) * 0.36)
    vg.lineTo(bxM + (txM - bxM) * 0.36, byM + (tyM - byM) * 0.36)
    vg.lineTo(bxR + (txR - bxR) * 0.36, byR + (tyR - byR) * 0.36)
    if detail then
      vg.moveTo(bxL + (txL - bxL) * 0.70, byL + (tyL - byL) * 0.70)
      vg.lineTo(bxM + (txM - bxM) * 0.70, byM + (tyM - byM) * 0.70)
      vg.lineTo(bxR + (txR - bxR) * 0.70, byR + (tyR - byR) * 0.70)
    end
    vg.stroke()

    -- Phase 2 vitrified emerald base veins
    if isP2 then
      local pulse = 0.58 + 0.26 * sin(fc * 0.14 + (oc.seed or 0))
      vg.beginPath()
      vg.moveTo(bxL + 6, byL - 2)
      vg.lineTo(bxL + 11, byL - h * 0.28)
      vg.lineTo(bxM - 4, byM - h * 0.42)
      vg.moveTo(bxR - 7, byR - 2)
      vg.lineTo(bxR - 12, byR - h * 0.24)
      vg.setStrokeColor(P2.ink, 0.65)
      vg.setLineWidth(2.8)
      vg.stroke()
      vg.setStrokeColor(P2.emeraldBright, pulse)
      vg.setLineWidth(1.35)
      vg.stroke()
    end

    -- Reactive fracture cracks after absorbing shard projectiles
    if hits >= 1 then
      vg.beginPath()
      vg.moveTo(txL + 6, tyL + 8)
      vg.lineTo(bxM - 2, byM - h * 0.48)
      vg.lineTo(bxR - 8, byR - h * 0.24)
      vg.moveTo(bxM - 2, byM - h * 0.48)
      vg.lineTo(bxL + 8, byL - h * 0.20)
      vg.setStrokeColor(P1.ink, 0.94)
      vg.setLineWidth(3.4)
      vg.stroke()
      vg.setStrokeColor(isP2 and P2.emeraldBright or PSTAG.crack, 0.88)
      vg.setLineWidth(1.4)
      vg.stroke()
    end

    -- Crisp center ridge highlight + outer ink silhouette
    vg.setStrokeColor(P1.collarSpec, 0.75)
    vg.setLineWidth(1.3)
    vg.beginPath()
    vg.moveTo(txL + 2, tyL)
    vg.lineTo(apexX, apexY + 1)
    vg.moveTo(bxM, byM - 2)
    vg.lineTo(txM, tyM)
    vg.stroke()

    vg.setStrokeColor(P1.ink, 0.96)
    vg.setLineWidth(2.2)
    vg.beginPath()
    vg.moveTo(bxL, byL)
    vg.lineTo(txL, tyL)
    vg.lineTo(apexX, apexY)
    vg.lineTo(txR, tyR)
    vg.lineTo(bxR, byR)
    vg.lineTo(bxM, byM)
    vg.closePath()
    vg.stroke()

    vg.setStrokeColor(P1.ink, 0.72)
    vg.setLineWidth(1.5)
    vg.beginPath()
    vg.moveTo(txL, tyL); vg.lineTo(txM, tyM); vg.lineTo(txR, tyR)
    vg.moveTo(txM, tyM); vg.lineTo(bxM, byM)
    vg.stroke()
  end

  vg.pop()
end

function M.drawOutcrops(boss, fc, mobAlpha)
  if not boss then return end
  local list = boss.outcrops
  if not list or #list == 0 then return end
  for i = 1, #list do
    local oc = list[i]
    if oc and not oc.dead then
      M.drawOutcrop(oc, fc, mobAlpha)
    end
  end
end

return M
