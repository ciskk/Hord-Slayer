-- Boss 1: Lorde Vampírico — Renderizador Direcional do MIST_DASH (Lança de Névoa & Enxame Predatório)
-- Zero-GC module: paleta Neo-Arcana gótica pré-compilada (obsidiana, carmesim arterial, ouro imperial),
-- 100% orientado por e.mistAngle, sem elipses chapadas e sem roxo legado.

local vg = require("src.render.vg")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local sqrt = math.sqrt
local abs = math.abs
local atan2 = math.atan2
local PI = math.pi
local TAU = PI * 2

local BODY_PARTS = nil

function M.bindParts(parts)
  BODY_PARTS = parts
end

function M.getParts()
  return BODY_PARTS
end

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

-- ============================================================================
-- Pre-compiled gradients & reusable descriptors (zero per-frame allocations)
-- ============================================================================
local function makeLinDesc(compiled)
  return {
    type = 1, x0 = 0, y0 = 0, x1 = 1, y1 = 0, r0 = 0, r1 = 0,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId,
  }
end

local function makeRadDesc(compiled)
  return {
    type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId,
  }
end

local function setLin(g, x0, y0, x1, y1)
  g.x0, g.y0, g.x1, g.y1 = x0, y0, x1, y1
  return g
end

local function setRad(g, x0, y0, r0, x1, y1, r1)
  g.x0, g.y0, g.r0, g.x1, g.y1, g.r1 = x0, y0, max(0, r0), x1, y1, max(0.001, r1)
  return g
end

local G_TRAIL_PUFF_NORMAL = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(8, 1, 5, 0.56)" },
  { 0.45, "rgba(74, 5, 18, 0.28)" },
  { 0.78, "rgba(40, 3, 10, 0.10)" },
  { 1.00, "rgba(8, 1, 5, 0)" },
}))
local G_TRAIL_PUFF_ENR = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(24, 2, 8, 0.62)" },
  { 0.42, "rgba(168, 13, 41, 0.36)" },
  { 0.76, "rgba(92, 6, 22, 0.14)" },
  { 1.00, "rgba(16, 2, 6, 0)" },
}))

local G_GROUND_STREAK = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(4, 0, 8, 0.44)" },
  { 0.58, "rgba(6, 1, 10, 0.18)" },
  { 1.00, "rgba(4, 0, 8, 0)" },
}))

local G_PLUME_OUTER_NORMAL = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(10, 1, 5, 0.68)" },
  { 0.45, "rgba(96, 8, 28, 0.34)" },
  { 0.78, "rgba(42, 3, 12, 0.12)" },
  { 1.00, "rgba(8, 1, 5, 0)" },
}))
local G_PLUME_OUTER_ENR = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(28, 2, 10, 0.72)" },
  { 0.42, "rgba(196, 15, 48, 0.44)" },
  { 0.76, "rgba(98, 7, 24, 0.16)" },
  { 1.00, "rgba(16, 2, 6, 0)" },
}))

local G_MANTLE_NORMAL = makeLinDesc(vg.compileStops({
  { 0.00, "rgba(6, 0, 3, 0.04)" },
  { 0.30, "rgba(10, 1, 6, 0.88)" },
  { 0.68, "rgba(32, 4, 12, 0.94)" },
  { 0.92, "rgba(106, 9, 28, 0.96)" },
  { 1.00, "rgba(214, 18, 54, 0.94)" },
}))
local G_MANTLE_ENR = makeLinDesc(vg.compileStops({
  { 0.00, "rgba(12, 1, 5, 0.06)" },
  { 0.28, "rgba(24, 2, 9, 0.90)" },
  { 0.66, "rgba(74, 6, 20, 0.95)" },
  { 0.90, "rgba(168, 13, 40, 0.97)" },
  { 1.00, "rgba(255, 58, 76, 0.96)" },
}))

local G_CORE_NORMAL = makeLinDesc(vg.compileStops({
  { 0.00, "rgba(56, 4, 14, 0)" },
  { 0.48, "rgba(134, 10, 32, 0.46)" },
  { 0.86, "rgba(224, 18, 58, 0.78)" },
  { 1.00, "rgba(255, 198, 210, 0.86)" },
}))
local G_CORE_ENR = makeLinDesc(vg.compileStops({
  { 0.00, "rgba(88, 6, 22, 0)" },
  { 0.46, "rgba(196, 16, 48, 0.62)" },
  { 0.84, "rgba(255, 48, 68, 0.88)" },
  { 1.00, "rgba(255, 228, 192, 0.94)" },
}))

local G_EYE_GLOW_NORMAL = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 23, 68, 0.72)" },
  { 0.55, "rgba(200, 14, 48, 0.28)" },
  { 1.00, "rgba(255, 23, 68, 0)" },
}))
local G_EYE_GLOW_ENR = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 64, 92, 0.88)" },
  { 0.55, "rgba(255, 23, 68, 0.36)" },
  { 1.00, "rgba(255, 23, 68, 0)" },
}))

local G_HEART_EMBER = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 220, 190, 0.88)" },
  { 0.38, "rgba(255, 23, 68, 0.65)" },
  { 1.00, "rgba(122, 10, 32, 0)" },
}))

local G_WINDUP_TENDRIL_NORMAL = makeLinDesc(vg.compileStops({
  { 0.00, "rgba(10, 1, 5, 0.86)" },
  { 0.55, "rgba(168, 13, 41, 0.62)" },
  { 1.00, "rgba(168, 13, 41, 0)" },
}))
local G_WINDUP_TENDRIL_ENR = makeLinDesc(vg.compileStops({
  { 0.00, "rgba(22, 2, 8, 0.90)" },
  { 0.55, "rgba(255, 71, 87, 0.74)" },
  { 1.00, "rgba(255, 71, 87, 0)" },
}))

local G_PIVOT_SWIRL_NORMAL = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(10, 1, 5, 0.62)" },
  { 0.52, "rgba(140, 12, 34, 0.34)" },
  { 1.00, "rgba(10, 1, 5, 0)" },
}))
local G_PIVOT_SWIRL_ENR = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(22, 2, 8, 0.66)" },
  { 0.50, "rgba(218, 22, 58, 0.42)" },
  { 1.00, "rgba(16, 2, 6, 0)" },
}))

local G_SKID_PLUME_NORMAL = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(12, 2, 8, 0.64)" },
  { 0.54, "rgba(128, 10, 32, 0.34)" },
  { 1.00, "rgba(12, 2, 8, 0)" },
}))
local G_SKID_PLUME_ENR = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(24, 2, 8, 0.68)" },
  { 0.52, "rgba(212, 20, 56, 0.42)" },
  { 1.00, "rgba(16, 2, 6, 0)" },
}))

local G_BURST_CORE_NORMAL = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 244, 224, 0.88)" },
  { 0.38, "rgba(255, 23, 68, 0.52)" },
  { 1.00, "rgba(255, 23, 68, 0)" },
}))
local G_BURST_CORE_ENR = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 248, 210, 0.94)" },
  { 0.42, "rgba(255, 58, 76, 0.64)" },
  { 1.00, "rgba(255, 23, 68, 0)" },
}))

-- 9 pre-allocated articulated swarm bats in arrowhead formation (local +X = forward)
local SWARM_BATS = {
  -- Vanguard flanks (3)
  { baseX =  20, baseY = -34, halfSpan = 10.0, speed = 0.64, phase = 0.2, ampY = 4.5, freqY = 0.21, fg = true  },
  { baseX =  18, baseY =  35, halfSpan =  9.6, speed = 0.67, phase = 2.1, ampY = 4.2, freqY = 0.23, fg = true  },
  { baseX =  -6, baseY = -48, halfSpan =  9.0, speed = 0.58, phase = 4.0, ampY = 5.0, freqY = 0.19, fg = false },
  -- Body stream (4)
  { baseX = -24, baseY =  50, halfSpan =  9.2, speed = 0.62, phase = 1.4, ampY = 5.2, freqY = 0.20, fg = true  },
  { baseX = -30, baseY = -24, halfSpan =  8.2, speed = 0.72, phase = 3.3, ampY = 3.8, freqY = 0.26, fg = false },
  { baseX = -46, baseY =  26, halfSpan =  8.4, speed = 0.60, phase = 5.0, ampY = 4.6, freqY = 0.22, fg = false },
  { baseX = -56, baseY = -52, halfSpan =  8.0, speed = 0.56, phase = 0.9, ampY = 5.6, freqY = 0.18, fg = true  },
  -- Rear wake (2)
  { baseX = -72, baseY = -16, halfSpan =  7.4, speed = 0.69, phase = 2.7, ampY = 4.0, freqY = 0.25, fg = false },
  { baseX = -86, baseY =  28, halfSpan =  7.2, speed = 0.65, phase = 4.8, ampY = 4.8, freqY = 0.21, fg = true  },
}

local function drawFallbackBat(bx, by, halfSpan, flap, tilt, alpha, bodyCol, eyeCol)
  if alpha <= 0.005 then return end
  vg.push()
  vg.translate(bx, by)
  vg.rotate(tilt)
  vg.mulAlpha(alpha)
  local hs = halfSpan
  vg.setFillColor(bodyCol or "#0b0105")
  vg.beginPath()
  vg.moveTo(-hs, flap)
  vg.lineTo(0, -hs * 0.4)
  vg.lineTo(0, hs * 0.35)
  vg.closePath()
  vg.moveTo(0, -hs * 0.4)
  vg.lineTo(hs, flap)
  vg.lineTo(0, hs * 0.35)
  vg.closePath()
  vg.fill()
  if eyeCol then
    vg.setFillColor(eyeCol)
    vg.fillRect(-halfSpan * 0.14, -halfSpan * 0.12, 1.2, 1.2)
    vg.fillRect(halfSpan * 0.06, -halfSpan * 0.12, 1.2, 1.2)
  end
  vg.pop()
end

local function drawBat(bx, by, halfSpan, flap, tilt, alpha, bodyCol, eyeCol, rimCol)
  if BODY_PARTS and BODY_PARTS.drawArticulatedBat then
    BODY_PARTS.drawArticulatedBat(bx, by, halfSpan, flap, tilt, alpha, bodyCol, eyeCol, rimCol)
  else
    drawFallbackBat(bx, by, halfSpan, flap, tilt, alpha, bodyCol, eyeCol)
  end
end

-- ============================================================================
-- 1. Continuous feathered mist trail & sinuous crimson filaments (world-local)
-- ============================================================================
function M.drawMistTrail(e, fc, isEnraged)
  local list = e.afterimages
  if not list or #list == 0 then
    list = e.afterImages
  end
  if not list or #list == 0 then return end

  local n = #list
  local ex, ey = e.x or 0, e.y or 0
  local baseAng = e.mistAngle or (((e.facing or 1) >= 0) and 0 or PI)
  local enr = not not isEnraged
  local puffGrad = enr and G_TRAIL_PUFF_ENR or G_TRAIL_PUFF_NORMAL

  -- Support both newest-at-end (runtime) and newest-at-start (QA mocks) without allocating
  local firstLife = list[1].life or 0
  local lastLife = list[n].life or 0
  local iStart, iEnd, iStep = 1, n, 1
  if firstLife < lastLife then
    iStart, iEnd, iStep = n, 1, -1
  end

  -- 1A. Feathered dark-crimson mist clouds elongated along travel vector
  for i = iStart, iEnd, iStep do
    local ai = list[i]
    local lifeFrac = clamp01((ai.life or 0) / max(1, ai.maxLife or 16))
    if lifeFrac > 0.02 then
      local nAng = ai.angle or baseAng
      local perpX, perpY = -sin(nAng), cos(nAng)
      local curl = sin(fc * 0.19 + i * 1.5) * (4.0 + (1 - lifeFrac) * 9.0)
      local rx = (ai.x or ex) - ex + perpX * curl
      local ry = (ai.y or ey) - ey + perpY * curl
      local puffR = (26 + (1 - lifeFrac) * 18) * (0.85 + 0.25 * (ai.speedFrac or 1.0))

      vg.push()
      vg.translate(rx, ry)
      vg.rotate(nAng)
      vg.scale(1.68, 0.74)
      vg.mulAlpha((0.30 + 0.70 * lifeFrac) * (enr and 0.96 or 0.88))
      vg.setFillGradient(setRad(puffGrad, 0, 0, 2, 0, 0, puffR))
      vg.fillCircle(0, 0, puffR, 14)
      vg.setFillGradient(nil)
      vg.pop()
    end
  end

  -- 1B. Continuous tapering central spine + twin sinuous crimson filaments
  vg.setLineCap("round")
  vg.setLineJoin("round")

  local prevX, prevY = 0, 0
  local prevOffX, prevOffY = -sin(baseAng) * 11, cos(baseAng) * 11
  local segIdx = 0
  for i = iStart, iEnd, iStep do
    local ai = list[i]
    local lifeFrac = clamp01((ai.life or 0) / max(1, ai.maxLife or 16))
    if lifeFrac > 0.02 then
      segIdx = segIdx + 1
      local nAng = ai.angle or baseAng
      local perpX, perpY = -sin(nAng), cos(nAng)
      local curX = (ai.x or ex) - ex
      local curY = (ai.y or ey) - ey

      -- Central dark-crimson core ribbon
      local spineW = 16 * lifeFrac + 2.0
      vg.setStrokeColor(enr and 168 / 255 or 96 / 255, enr and 14 / 255 or 8 / 255, enr and 42 / 255 or 26 / 255, 0.44 * lifeFrac)
      vg.setLineWidth(spineW)
      vg.beginPath()
      vg.moveTo(prevX, prevY)
      vg.lineTo(curX, curY)
      vg.stroke()

      -- Twin lateral filaments fanning gently outward as mist dissipates
      local spread = 12 + (1 - lifeFrac) * 14
      local wave = sin(fc * 0.24 + i * 1.4) * 5.0
      local curOffX = perpX * (spread + wave)
      local curOffY = perpY * (spread + wave)
      local curOff2X = -perpX * (spread - wave * 0.8)
      local curOff2Y = -perpY * (spread - wave * 0.8)

      if enr then
        vg.setStrokeColor(1, 71 / 255, 87 / 255, 0.62 * lifeFrac)
      else
        vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.50 * lifeFrac)
      end
      vg.setLineWidth(1.2 + 1.8 * lifeFrac)
      vg.beginPath()
      vg.moveTo(prevX + prevOffX, prevY + prevOffY)
      vg.lineTo(curX + curOffX, curY + curOffY)
      vg.moveTo(prevX - prevOffX, prevY - prevOffY)
      vg.lineTo(curX + curOff2X, curY + curOff2Y)
      vg.stroke()

      -- Phase 2 molten gold-crimson inner hairline filament
      if enr then
        vg.setStrokeColor(1, 177 / 255, 66 / 255, 0.46 * lifeFrac)
        vg.setLineWidth(0.9 + 0.9 * lifeFrac)
        vg.beginPath()
        vg.moveTo(prevX, prevY)
        vg.lineTo(curX, curY)
        vg.stroke()
      end

      prevX, prevY = curX, curY
      prevOffX, prevOffY = curOffX, curOffY

      -- 1C. Shedding micro-bats flying forward along the wake every 2nd node
      if (segIdx % 2 == 0) and lifeFrac > 0.28 then
        local side = ((segIdx % 4 == 0) and 1 or -1)
        local lat = side * (16 + (1 - lifeFrac) * 14 + sin(fc * 0.28 + i * 2.1) * 4)
        local bx = curX + perpX * lat
        local by = curY + perpY * lat
        local flap = sin(fc * (enr and 0.72 or 0.56) + i * 1.9) * 3.8
        local rim = enr and "rgba(255, 118, 117, 0.72)" or "rgba(255, 78, 96, 0.50)"
        drawBat(bx, by, 5.2 + 2.6 * lifeFrac, flap, nAng + PI * 0.5, min(1, lifeFrac * 1.15), "#090105", "#ff1744", rim)
      end
    end
  end

  vg.setLineCap("butt")
  vg.setLineJoin("miter")
end

-- ============================================================================
-- 2. Aerodynamic winged mist spearhead & vampiric crest (oriented by mistAngle)
-- ============================================================================
local function drawSwarmLayer(fc, isEnr, stretch, wantFg)
  local flapFreq = isEnr and 0.78 or 0.62
  local rimCol = isEnr and "rgba(255, 110, 118, 0.78)" or "rgba(255, 78, 96, 0.58)"
  local bodyCol = isEnr and "#160208" or "#090105"
  local eyeCol = isEnr and "#ff4757" or "#ff1744"

  for i = 1, #SWARM_BATS do
    local b = SWARM_BATS[i]
    if b.fg == wantFg then
      local osc = sin(fc * b.freqY + b.phase)
      local bx = b.baseX * stretch + cos(fc * 0.16 + b.phase) * 5.0
      local by = b.baseY + osc * b.ampY
      local flap = sin(fc * flapFreq + b.phase * 1.7) * (b.halfSpan * 0.62)
      local bank = osc * 0.22
      local alpha = isEnr and 0.96 or 0.90
      -- drawArticulatedBat faces -Y in local space; add +PI/2 so it flies toward +X (mistAngle)
      drawBat(bx, by, b.halfSpan, flap, PI * 0.5 + bank, alpha, bodyCol, eyeCol, rimCol)
    end
  end
end

local function drawWingedMantle(R, s, fc, isEnr)
  local mantleGrad = isEnr and G_MANTLE_ENR or G_MANTLE_NORMAL
  local wave = sin(fc * 0.42) * 5.0
  local tipX = R * 1.36 * s
  local shX = R * 0.18 * s
  local shY = R * 0.46
  local hipX = -R * 0.68 * s
  local hipY = R * 0.36
  local tailX = -R * 2.28 * s
  local midWingX = -R * 0.26 * s
  local midWingY = R * 0.92
  local wingTipX = -R * 0.92 * s
  local wingTipY = R * 1.24 + wave

  vg.setFillGradient(setLin(mantleGrad, tailX, 0, tipX, 0))

  -- Strictly convex central spearhead hull
  vg.beginPath()
  vg.moveTo(tipX, 0)
  vg.lineTo(shX, -shY)
  vg.lineTo(hipX, -hipY)
  vg.lineTo(tailX, 0)
  vg.lineTo(hipX, hipY)
  vg.lineTo(shX, shY)
  vg.closePath()
  vg.fill()

  -- Symmetric wide swept bat-wing foils (strictly convex quads + outer scalloped blade)
  for side = -1, 1, 2 do
    local wySh = side * shY * 0.86
    local wyMid = side * midWingY
    local wyTip = side * wingTipY
    local wyBack = side * (R * 0.64 + wave * 0.45)
    local wyHip = side * hipY * 0.92
    local wyRoot = side * R * 0.18

    -- Inner swept wing panel (2 strictly convex triangles)
    vg.beginPath()
    vg.moveTo(R * 0.56 * s, side * R * 0.26)
    vg.lineTo(shX, wySh)
    vg.lineTo(-R * 0.54 * s, wyHip)
    vg.closePath()
    vg.moveTo(shX, wySh)
    vg.lineTo(midWingX, wyMid)
    vg.lineTo(-R * 0.54 * s, wyHip)
    vg.closePath()
    vg.fill()

    -- Outer wide razor wingtip blade
    vg.beginPath()
    vg.moveTo(midWingX, wyMid)
    vg.lineTo(wingTipX, wyTip)
    vg.lineTo(-R * 0.88 * s, wyBack)
    vg.lineTo(-R * 0.54 * s, wyHip)
    vg.closePath()
    vg.fill()

    -- Secondary Hexa-Alar trailing wing spur on Phase 2 enraged
    if isEnr then
      vg.beginPath()
      vg.moveTo(-R * 0.48 * s, wyRoot)
      vg.lineTo(-R * 1.18 * s, side * (R * 0.94 - wave * 0.5))
      vg.lineTo(-R * 1.44 * s, side * (R * 0.48 - wave * 0.35))
      vg.lineTo(-R * 0.96 * s, wyRoot * 0.85)
      vg.closePath()
      vg.fill()
    end
  end

  vg.setFillGradient(nil)

  -- Wing bone membrane folds & subtle crimson veins
  vg.setStrokeColor(isEnr and "rgba(255, 71, 87, 0.48)" or "rgba(231, 76, 60, 0.36)")
  vg.setLineWidth(1.3)
  vg.beginPath()
  for side = -1, 1, 2 do
    vg.moveTo(R * 0.30 * s, side * R * 0.22)
    vg.quadraticCurveTo(-R * 0.22 * s, side * R * 0.66, wingTipX + 4, side * (wingTipY - 4))
    vg.moveTo(-R * 0.04 * s, side * R * 0.24)
    vg.quadraticCurveTo(-R * 0.48 * s, side * R * 0.46, -R * 1.06 * s, side * R * 0.42)
  end
  vg.stroke()

  -- Refined gothic trim ONLY along outer leading edges (keeps nose sleek, never looks like a yellow kite)
  vg.setLineJoin("round")
  vg.setLineCap("round")
  vg.setStrokeColor(isEnr and "rgba(255, 71, 87, 0.92)" or "rgba(201, 158, 26, 0.82)")
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.moveTo(wingTipX, -wingTipY)
  vg.quadraticCurveTo(shX * 0.5, -midWingY * 0.78, tipX, 0)
  vg.quadraticCurveTo(shX * 0.5,  midWingY * 0.78, wingTipX,  wingTipY)
  vg.stroke()

  -- Crisp crimson-white apex highlight
  vg.setStrokeColor(isEnr and "rgba(255, 190, 120, 0.82)" or "rgba(255, 214, 222, 0.68)")
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(R * 0.58 * s, -R * 0.24)
  vg.lineTo(tipX, 0)
  vg.lineTo(R * 0.58 * s, R * 0.24)
  vg.stroke()
  vg.setLineJoin("miter")
  vg.setLineCap("butt")
end

local function drawArterialCoreAndSlipstream(R, s, fc, isEnr)
  local coreGrad = isEnr and G_CORE_ENR or G_CORE_NORMAL
  local tipX = R * 1.28 * s
  local tailX = -R * 1.42 * s
  local halfW = R * 0.30

  -- Inner arterial teardrop
  vg.setFillGradient(setLin(coreGrad, tailX, 0, tipX, 0))
  vg.beginPath()
  vg.moveTo(tipX, 0)
  vg.quadraticCurveTo(R * 0.24 * s, -halfW * 1.25, tailX, 0)
  vg.quadraticCurveTo(R * 0.24 * s,  halfW * 1.25, tipX, 0)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)

  -- 4 crisp slipstream cutting arcs shearing over shoulders
  local phase = sin(fc * 0.55) * 4.0
  vg.setLineCap("round")
  vg.setStrokeColor(isEnr and "rgba(255, 71, 87, 0.80)" or "rgba(255, 23, 68, 0.72)")
  vg.setLineWidth(1.6)
  vg.beginPath()
  vg.moveTo(R * 1.10 * s, -R * 0.22)
  vg.quadraticCurveTo(R * 0.14 * s, -R * 0.66, -R * 1.04 * s - phase, -R * 0.84)
  vg.moveTo(R * 1.10 * s,  R * 0.22)
  vg.quadraticCurveTo(R * 0.14 * s,  R * 0.66, -R * 1.04 * s + phase,  R * 0.84)
  vg.stroke()

  vg.setStrokeColor(isEnr and "rgba(241, 196, 15, 0.68)" or "rgba(255, 214, 222, 0.58)")
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(R * 0.86 * s, -R * 0.42)
  vg.quadraticCurveTo(-R * 0.16 * s, -R * 0.82, -R * 1.32 * s + phase * 0.6, -R * 0.64)
  vg.moveTo(R * 0.86 * s,  R * 0.42)
  vg.quadraticCurveTo(-R * 0.16 * s,  R * 0.82, -R * 1.32 * s - phase * 0.6,  R * 0.64)
  vg.stroke()

  -- Parabolic bow shockwave arc right at the spear apex
  local shockX = R * 1.48 * s
  vg.setStrokeColor(isEnr and "rgba(255, 238, 200, 0.86)" or "rgba(255, 214, 222, 0.78)")
  vg.setLineWidth(1.9)
  vg.beginPath()
  vg.moveTo(R * 0.92 * s, -R * 0.46)
  vg.quadraticCurveTo(shockX + R * 0.20 * s, 0, R * 0.92 * s, R * 0.46)
  vg.stroke()
  vg.setLineCap("butt")
end

local function drawVampiricCrest(R, s, ang, fc, isEnr)
  -- Flip vertically when dashing left so crown & high collar stay right-side up
  local flipY = (cos(ang) < -0.01) and -1 or 1
  local goldTrim = isEnr and "#ff4757" or "#f1c40f"
  local eyeCol = isEnr and "#ff3b5c" or "#ff1744"
  local eyeGlow = isEnr and G_EYE_GLOW_ENR or G_EYE_GLOW_NORMAL
  local pulse = sin(fc * 0.32)

  vg.push()
  vg.translate(R * 0.38 * s, 0)
  vg.scale(1, flipY)

  -- Spectral Heart Reliquary ember pulsing behind the collar
  local heartR = 8.5 + pulse * 1.8
  vg.setFillGradient(setRad(G_HEART_EMBER, -12, 0, 1, -12, 0, heartR * 1.9))
  vg.fillCircle(-12, 0, heartR * 1.9, 16)
  vg.setFillGradient(nil)
  vg.setFillColor(isEnr and "#ff4757" or "#ff1744")
  vg.fillCircle(-12, 0, 2.8 + pulse * 0.5, 10)

  -- Swept Dracula high collar flares open toward +X (3 strictly convex quads)
  vg.setFillColor(isEnr and "rgba(22, 3, 9, 0.90)" or "rgba(10, 1, 5, 0.88)")
  vg.beginPath()
  vg.moveTo(4, -12)
  vg.lineTo(-24, -22)
  vg.lineTo(-14, -8)
  vg.lineTo(-4, 0)
  vg.closePath()
  vg.moveTo(4, 12)
  vg.lineTo(-4, 0)
  vg.lineTo(-14, 8)
  vg.lineTo(-24, 18)
  vg.closePath()
  vg.moveTo(-4, 0)
  vg.lineTo(-14, -8)
  vg.lineTo(-22, 0)
  vg.lineTo(-14, 8)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.3)
  vg.beginPath()
  vg.moveTo(4, -12); vg.lineTo(-24, -22); vg.lineTo(-14, -8)
  vg.moveTo(4,  12); vg.lineTo(-24,  18); vg.lineTo(-14,  8)
  vg.stroke()

  -- 3 swept imperial crown spikes raked back along the top crest
  vg.setFillColor(isEnr and "#350610" or "#141416")
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.05)
  vg.beginPath()
  vg.moveTo(0, -10)
  vg.lineTo(-11, -21)
  vg.lineTo(-3, -10)
  vg.closePath()
  vg.fill(); vg.stroke()

  vg.beginPath()
  vg.moveTo(4, -8)
  vg.lineTo(-6, -24 - (isEnr and 3 or 0))
  vg.lineTo(1, -9)
  vg.closePath()
  vg.fill(); vg.stroke()

  vg.beginPath()
  vg.moveTo(7, -6)
  vg.lineTo(-1, -18)
  vg.lineTo(5, -7)
  vg.closePath()
  vg.fill(); vg.stroke()

  vg.setFillColor("#ffffff")
  vg.fillRect(-7, -25 - (isEnr and 3 or 0), 2, 2)

  -- Predatory crimson eye trails streaming 30-42px backward into slipstream
  local trailLen = (isEnr and 42 or 30) + pulse * 4.0
  local wave = sin(fc * 0.45) * 2.8
  vg.setLineCap("round")
  vg.setStrokeColor(isEnr and "rgba(255, 64, 92, 0.88)" or "rgba(255, 23, 68, 0.80)")
  vg.setLineWidth(2.3)
  vg.beginPath()
  vg.moveTo(11, -6.2)
  vg.quadraticCurveTo(-2, -12.0 - wave, 11 - trailLen, -8.5 + wave)
  vg.moveTo(11, 6.2)
  vg.quadraticCurveTo(-2, 12.0 + wave, 11 - trailLen * 0.92, 8.5 - wave)
  vg.stroke()
  vg.setLineCap("butt")

  -- Twin radial crimson eye halos
  vg.setFillGradient(setRad(eyeGlow, 11, -6.2, 1, 11, -6.2, 11.5))
  vg.fillCircle(11, -6.2, 11.5, 14)
  vg.setFillGradient(setRad(eyeGlow, 11, 6.2, 1, 11, 6.2, 11.5))
  vg.fillCircle(11, 6.2, 11.5, 14)
  vg.setFillGradient(nil)

  -- Sharp glowing vampire eye cores + crisp white specular slits
  vg.setFillColor(eyeCol)
  vg.fillEllipse(11, -6.2, 5.2, 2.3, -0.28, 12)
  vg.fillEllipse(11,  6.2, 5.2, 2.3,  0.28, 12)
  vg.setFillColor("#ffffff")
  vg.fillEllipse(11.6, -6.2, 2.4, 0.9, -0.28, 8)
  vg.fillEllipse(11.6,  6.2, 2.4, 0.9,  0.28, 8)

  vg.pop()
end

-- ============================================================================
-- 3. Zero-Pop Transition VFX (WINDUP, DISSOLVE, PIVOT F2, BRAKE & DAGGER BURST)
-- ============================================================================
function M.drawWindupMist(e, fc, wp, isEnr)
  if not e then return end
  local p = clamp01(wp or 0)
  local enr = not not isEnr
  local aim = e.aimAngle or (((e.facing or 1) >= 0) and 0 or PI)
  local tendrilGrad = enr and G_WINDUP_TENDRIL_ENR or G_WINDUP_TENDRIL_NORMAL

  -- Contracting dark condensation ring beneath cape hem (wide enough to frame the cloak)
  local rx = 96 - 24 * p
  local ry = 36 - 9 * p
  vg.setFillColor(enr and "rgba(120, 10, 30, 0.24)" or "rgba(10, 1, 5, 0.34)")
  vg.fillEllipse(0, 48, rx, ry, 0, 24)
  vg.setStrokeColor(enr and 1 or 241 / 255, enr and 71 / 255 or 196 / 255, enr and 87 / 255 or 15 / 255, 0.42 + 0.48 * p)
  vg.setLineWidth(1.8 + 1.0 * p)
  vg.strokeEllipse(0, 48, rx, ry, 0, 24)
  vg.setStrokeColor(enr and 1 or 224 / 255, enr and 177 / 255 or 18 / 255, enr and 66 / 255 or 58 / 255, 0.32 + 0.40 * p)
  vg.setLineWidth(1.1)
  vg.strokeEllipse(0, 48, rx * 0.80, ry * 0.80, 0, 20)

  -- Directional tendrils & gathering bats streaming along aimAngle outside wing silhouette (batched)
  vg.push()
  vg.rotate(aim)
  vg.setLineCap("round")
  local lenBase = 72 + 92 * p
  vg.setStrokeGradient(setLin(tendrilGrad, 16, 0, 22 + lenBase, 0))
  vg.setLineWidth(4.6 * (0.75 + 0.35 * p))
  vg.beginPath()
  for k = 1, 4 do
    local side = (k % 2 == 0) and 1 or -1
    local tier = (k <= 2) and 1 or 2
    local x0 = (tier == 1) and 22 or 10
    local y0 = side * ((tier == 1) and 22 or 44)
    local tLen = lenBase * ((tier == 1) and 1.05 or 0.88)
    local wave = sin(fc * 0.28 + k * 1.6) * (6 + 4 * p)
    local x1 = x0 + tLen
    local y1 = y0 * (0.48 - 0.16 * p) + wave * 0.5
    vg.moveTo(x0, y0)
    vg.quadraticCurveTo(x0 + tLen * 0.48, y0 * 0.85 + wave, x1, y1)
  end
  vg.stroke()
  vg.setStrokeGradient(nil)

  -- High-contrast crimson inner filaments (batched)
  vg.setStrokeColor(1, enr and 71 / 255 or 23 / 255, enr and 87 / 255 or 68 / 255, 0.38 + 0.42 * p)
  vg.setLineWidth(1.3)
  vg.beginPath()
  for k = 1, 4 do
    local side = (k % 2 == 0) and 1 or -1
    local tier = (k <= 2) and 1 or 2
    local x0 = (tier == 1) and 22 or 10
    local y0 = side * ((tier == 1) and 22 or 44)
    local tLen = lenBase * ((tier == 1) and 1.05 or 0.88)
    local wave = sin(fc * 0.28 + k * 1.6) * (6 + 4 * p)
    local x1 = x0 + tLen
    local y1 = y0 * (0.48 - 0.16 * p) + wave * 0.5
    vg.moveTo(x0 + 8, y0)
    vg.quadraticCurveTo(x0 + tLen * 0.46, y0 * 0.82 + wave, x1 - 12, y1)
  end
  vg.stroke()
  vg.setLineCap("butt")

  if p > 0.20 then
    local bAlpha = clamp01((p - 0.20) / 0.35) * 0.94
    local rim = enr and "rgba(255, 118, 117, 0.78)" or "rgba(255, 78, 96, 0.62)"
    for b = 1, 3 do
      local spread = (b - 2) * 32 * (1.05 - 0.22 * p)
      local bx = 44 + b * 24 + p * 34 + sin(fc * 0.22 + b) * 4
      local by = spread + sin(fc * 0.30 + b * 2.1) * 5
      local flap = sin(fc * 0.66 + b * 1.8) * 4.5
      drawBat(bx, by, 7.2 + p * 1.8, flap, PI * 0.5 + sin(fc * 0.24 + b) * 0.16, bAlpha, "#090105", "#ff1744", rim)
    end
  end
  vg.pop()
end

function M.drawPivotFx(e, fc, pp, isEnr)
  if not e then return end
  local p = clamp01(pp or 0)
  local enr = not not isEnr
  local swirlGrad = enr and G_PIVOT_SWIRL_ENR or G_PIVOT_SWIRL_NORMAL
  local oldAng = e.mistAngle or 0
  local newAng = e.aimAngle or (((e.facing or 1) >= 0) and 0 or PI)
  local diff = (newAng - oldAng + PI) % TAU - PI
  local spinDir = (diff >= 0) and 1 or -1

  -- 1. Keep incoming trail from dash 1 alive (zero hard pop)
  M.drawMistTrail(e, fc, enr)

  -- 2. Shallow isometric swirl beneath cape hem (frames wide F2 wings cleanly)
  vg.push()
  vg.translate(0, 48)
  vg.scale(1.0, 0.44)
  local swirlR = 104 - 14 * p
  vg.setFillGradient(setRad(swirlGrad, 0, 0, 4, 0, 0, swirlR))
  vg.fillCircle(0, 0, swirlR, 16)
  vg.setFillGradient(nil)

  local spinAng = fc * 0.14 * spinDir + p * 2.2 * spinDir
  vg.setLineCap("round")
  vg.setStrokeColor(enr and 1 or 224 / 255, enr and 71 / 255 or 18 / 255, enr and 87 / 255 or 58 / 255, 0.84)
  vg.setLineWidth(4.0)
  vg.beginPath()
  vg.arc(0, 0, swirlR * 0.86, spinAng, spinAng + 2.05, false, 18)
  vg.moveTo(cos(spinAng + PI) * swirlR * 0.86, sin(spinAng + PI) * swirlR * 0.86)
  vg.arc(0, 0, swirlR * 0.86, spinAng + PI, spinAng + PI + 2.05, false, 18)
  vg.stroke()
  vg.setStrokeColor(enr and 1 or 241 / 255, enr and 177 / 255 or 196 / 255, enr and 66 / 255 or 15 / 255, 0.78)
  vg.setLineWidth(1.9)
  vg.beginPath()
  vg.arc(0, 0, swirlR * 0.68, spinAng + 0.35, spinAng + 1.85, false, 14)
  vg.moveTo(cos(spinAng + PI + 0.35) * swirlR * 0.68, sin(spinAng + PI + 0.35) * swirlR * 0.68)
  vg.arc(0, 0, swirlR * 0.68, spinAng + PI + 0.35, spinAng + PI + 1.85, false, 14)
  vg.stroke()
  vg.setLineCap("butt")
  vg.pop()

  -- 4 skimming articulated bats orbiting OUTSIDE the pivot cloak
  local rX = 94 - 10 * p
  local rY = 38 - 4 * p
  local rim = enr and "rgba(255, 118, 117, 0.82)" or "rgba(255, 78, 96, 0.64)"
  for i = 0, 3 do
    local ba = fc * 0.18 * spinDir + i * (TAU / 4)
    local bx = cos(ba) * rX
    local by = 48 + sin(ba) * rY
    local tx = -sin(ba) * rX * spinDir
    local ty = cos(ba) * rY * spinDir
    local heading = atan2(ty, tx)
    local flap = sin(fc * 0.72 + i * 1.7) * 4.8
    drawBat(bx, by, 8.2, flap, heading + PI * 0.5, 0.94, "#090105", "#ff1744", rim)
  end

  -- 3. Forward pull tendrils announcing the 2nd dash angle (p > 0.45, batched)
  if p > 0.45 then
    local fp = clamp01((p - 0.45) / 0.55)
    local tendrilGrad = enr and G_WINDUP_TENDRIL_ENR or G_WINDUP_TENDRIL_NORMAL
    local lenMax = 56 + 64 * fp
    vg.push()
    vg.rotate(newAng)
    vg.setLineCap("round")
    vg.setStrokeGradient(setLin(tendrilGrad, 28, 0, 28 + lenMax * 1.15, 0))
    vg.setLineWidth(3.8 * (0.65 + 0.45 * fp))
    vg.beginPath()
    for k = -1, 1 do
      local y0 = k * 20
      local len = lenMax * (k == 0 and 1.15 or 0.92)
      local wave = sin(fc * 0.32 + k * 2.0) * 4.5
      vg.moveTo(28, y0)
      vg.quadraticCurveTo(28 + len * 0.5, y0 + wave, 28 + len, y0 * 0.35 + wave * 0.4)
    end
    vg.stroke()
    vg.setStrokeGradient(nil)
    vg.setStrokeColor(1, enr and 71 / 255 or 23 / 255, enr and 87 / 255 or 68 / 255, 0.52 * fp)
    vg.setLineWidth(1.2)
    vg.beginPath()
    for k = -1, 1 do
      local y0 = k * 20
      local len = lenMax * (k == 0 and 1.15 or 0.92)
      local wave = sin(fc * 0.32 + k * 2.0) * 4.5
      vg.moveTo(32, y0)
      vg.quadraticCurveTo(28 + len * 0.46, y0 + wave, 28 + len - 8, y0 * 0.35 + wave * 0.4)
    end
    vg.stroke()
    vg.setLineCap("butt")
    vg.pop()
  end
end

function M.drawBrakeBackFx(e, fc, bp, isEnr)
  if not e then return end
  local p = clamp01(bp or 0)
  local enr = not not isEnr
  local ang = e.mistAngle or (((e.facing or 1) >= 0) and 0 or PI)

  -- 1. Fade incoming trail gracefully (skip empty push/pop)
  if (e.afterimages and #e.afterimages > 0) or (e.afterImages and #e.afterImages > 0) then
    local trailAlpha = max(0.15, 1 - p * 1.15)
    vg.push()
    vg.mulAlpha(trailAlpha)
    M.drawMistTrail(e, fc, enr)
    vg.pop()
  end

  -- 2. Skid plume surging forward with inertia during first ~72%
  if p < 0.72 then
    local sp = p / 0.72
    local skidAlpha = (1 - sp * 0.72) * 0.94
    local dist = 42 + 48 * p
    vg.push()
    vg.rotate(ang)
    vg.mulAlpha(skidAlpha)
    vg.push()
    vg.translate(dist, 12)
    vg.scale(1.85, 0.72)
    vg.setFillGradient(setRad(enr and G_SKID_PLUME_ENR or G_SKID_PLUME_NORMAL, 0, 0, 4, 0, 0, 44))
    vg.fillCircle(0, 0, 44, 14)
    vg.setFillGradient(nil)
    vg.pop()

    vg.setLineCap("round")
    local x0 = 8 + dist * 0.35
    vg.setStrokeColor(enr and 168 / 255 or 96 / 255, enr and 16 / 255 or 8 / 255, enr and 44 / 255 or 26 / 255, 0.62)
    vg.setLineWidth(3.8 * (1 - sp * 0.40))
    vg.beginPath()
    for k = -1, 1 do
      local y0 = k * 20
      local x1 = dist + 44 + (k == 0 and 18 or 6)
      vg.moveTo(x0, y0)
      vg.quadraticCurveTo((x0 + x1) * 0.5, y0 * 1.2 + sin(fc * 0.30 + k) * 4, x1, y0 * 1.15)
    end
    vg.stroke()
    vg.setLineCap("butt")
    vg.pop()
  end

  -- 3. Gothic 12-mark runic seal under cape hem aligned to the 12 BLOOD_DAGGER angles
  if p >= 0.12 then
    local sealP = clamp01((p - 0.12) / 0.88)
    local rx = 108 - 18 * sealP
    local ry = rx * 0.44
    local glow = clamp01((p - 0.30) / 0.70)
    vg.push()
    vg.translate(0, 48)
    vg.mulAlpha(0.45 + 0.55 * sealP)

    vg.setFillColor(enr and "rgba(110, 8, 26, 0.24)" or "rgba(42, 4, 14, 0.26)")
    vg.fillEllipse(0, 0, rx, ry, 0, 22)

    vg.setStrokeColor(enr and 1 or 224 / 255, enr and 71 / 255 or 18 / 255, enr and 87 / 255 or 58 / 255, 0.76 + 0.22 * glow)
    vg.setLineWidth(2.4)
    vg.strokeEllipse(0, 0, rx, ry, 0, 22)

    vg.setStrokeColor(enr and 1 or 241 / 255, enr and 159 / 255 or 196 / 255, enr and 67 / 255 or 15 / 255, 0.65 + 0.32 * glow)
    vg.setLineWidth(1.4)
    vg.strokeEllipse(0, 0, rx * 0.80, ry * 0.80, 0, 20)

    -- 12 radial dagger ticks matching k * TAU / 12 (batched)
    local innerF = 0.72
    local outerF = 1.09 + 0.11 * glow
    local bright = 0.55 + 0.45 * glow
    vg.setLineCap("round")
    vg.setStrokeColor(1, bright * (enr and 0.65 or 0.78), bright * (enr and 0.45 or 0.20), 0.68 + 0.30 * glow)
    vg.setLineWidth(1.8 + 1.0 * glow)
    vg.beginPath()
    for k = 0, 11 do
      local a = k * (TAU / 12)
      local ca, sa = cos(a), sin(a)
      vg.moveTo(ca * rx * innerF, sa * ry * innerF)
      vg.lineTo(ca * rx * outerF, sa * ry * outerF)
    end
    vg.stroke()
    vg.setLineCap("butt")
    vg.pop()
  end
end

function M.drawBrakeFrontFx(e, fc, bp, isEnr)
  if not e then return end
  local p = clamp01(bp or 0)
  local enr = not not isEnr
  local ang = e.mistAngle or (((e.facing or 1) >= 0) and 0 or PI)

  -- 1. Peeling mist ribbons blowing forward off the rematerializing cloak (p < 0.60, batched)
  if p < 0.60 then
    local rp = p / 0.60
    local x0 = -16 + rp * 22
    vg.push()
    vg.rotate(ang)
    vg.mulAlpha((1 - rp) * 0.88)
    vg.setLineCap("round")
    vg.setStrokeColor(enr and 168 / 255 or 96 / 255, enr and 16 / 255 or 8 / 255, enr and 44 / 255 or 26 / 255, 0.72)
    vg.setLineWidth(5.0 * (1 - rp * 0.5))
    vg.beginPath()
    for k = 1, 4 do
      local yOff = (k - 2.5) * 18
      local x1 = x0 + 36 + rp * 26
      local wave = sin(fc * 0.26 + k * 1.4) * 5
      vg.moveTo(x0, yOff)
      vg.quadraticCurveTo((x0 + x1) * 0.5, yOff + wave, x1, yOff + wave * 0.5)
    end
    vg.stroke()
    vg.setLineCap("butt")

    local rim = enr and "rgba(255, 118, 117, 0.72)" or "rgba(255, 78, 96, 0.56)"
    for b = -1, 1, 2 do
      local bx = 12 + rp * 42
      local by = b * (24 + rp * 24)
      drawBat(bx, by, 7.0 * (1 - rp * 0.25), sin(fc * 0.68 + b) * 4.5, PI * 0.5 + b * 0.28, 1 - rp, "#090105", "#ff1744", rim)
    end
    vg.pop()
  end

  -- 2. Pre-release crystalline dagger ring (p > 0.70): keeps face, eyes & crown 100% clear
  if p > 0.70 then
    local clx = clamp01((p - 0.70) / 0.30)
    local by = 4
    -- Contained arterial core strictly over the Heart Reliquary (never covers face)
    local coreR = 11 + 7 * clx
    vg.setFillGradient(setRad(enr and G_BURST_CORE_ENR or G_BURST_CORE_NORMAL, 0, by, 2, 0, by, coreR))
    vg.fillCircle(0, by, coreR, 14)
    vg.setFillGradient(nil)

    -- Thin gothic containment ring framing torso with open gap at top for head/crown
    local ringR = 36 + 5 * clx
    local gapHalf = 0.52
    local a0 = -PI * 0.5 + gapHalf
    local a1 = PI * 1.5 - gapHalf
    vg.setLineCap("round")
    vg.setStrokeColor(1, enr and 46 / 255 or 23 / 255, enr and 85 / 255 or 68 / 255, 0.42 + 0.48 * clx)
    vg.setLineWidth(2.2)
    vg.beginPath()
    vg.arc(0, by, ringR, a0, a1, false, 22)
    vg.stroke()
    if enr then
      vg.setStrokeColor(1, 192 / 255, 92 / 255, 0.38 + 0.48 * clx)
    else
      vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, 0.34 + 0.42 * clx)
    end
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.arc(0, by, ringR - 3.5, a0 + 0.08, a1 - 0.08, false, 20)
    vg.stroke()

    -- 12 crystalline blood dagger blades aligned to exact shot angles (convex 4-vertex kites)
    local hw = 2.6 + 0.8 * clx
    for k = 0, 11 do
      local a = k * (TAU / 12)
      local ca, sa = cos(a), sin(a)
      local nx, ny = -sa, ca
      local rBase = (sa < -0.55) and (54 + 8 * clx) or (42 + 6 * clx)
      local rTip = rBase + 20 + 18 * clx
      local rMid = rBase + (rTip - rBase) * 0.34
      vg.beginPath()
      vg.moveTo(ca * rBase, by + sa * rBase)
      vg.lineTo(ca * rMid + nx * hw, by + sa * rMid + ny * hw)
      vg.lineTo(ca * rTip, by + sa * rTip)
      vg.lineTo(ca * rMid - nx * hw, by + sa * rMid - ny * hw)
      vg.closePath()
      vg.setFillColor(1, enr and 46 / 255 or 23 / 255, enr and 85 / 255 or 68 / 255, 0.45 + 0.50 * clx)
      vg.fill()
      vg.setStrokeColor(1, 1, 1, 0.55 + 0.42 * clx)
      vg.setLineWidth(1.15)
      vg.beginPath()
      vg.moveTo(ca * (rBase + 2), by + sa * (rBase + 2))
      vg.lineTo(ca * rTip, by + sa * rTip)
      vg.stroke()
    end

    -- Phase 2 alternating burned-gold needle blades telegraphing the 2nd dagger wave
    if enr then
      local hw2 = 1.9
      for k = 0, 11 do
        local a2 = k * (TAU / 12) + PI / 12
        local c2, s2 = cos(a2), sin(a2)
        local n2x, n2y = -s2, c2
        local rBase2 = ((s2 < -0.55) and (54 + 8 * clx) or (42 + 6 * clx)) + 4
        local rTip2 = rBase2 + 11 + 14 * clx
        local rMid2 = rBase2 + (rTip2 - rBase2) * 0.34
        vg.beginPath()
        vg.moveTo(c2 * rBase2, by + s2 * rBase2)
        vg.lineTo(c2 * rMid2 + n2x * hw2, by + s2 * rMid2 + n2y * hw2)
        vg.lineTo(c2 * rTip2, by + s2 * rTip2)
        vg.lineTo(c2 * rMid2 - n2x * hw2, by + s2 * rMid2 - n2y * hw2)
        vg.closePath()
        vg.setFillColor(1, 192 / 255, 92 / 255, 0.42 + 0.52 * clx)
        vg.fill()
        vg.setStrokeColor("#fff3d1")
        vg.setLineWidth(0.95)
        vg.beginPath()
        vg.moveTo(c2 * (rBase2 + 2), by + s2 * (rBase2 + 2))
        vg.lineTo(c2 * rTip2, by + s2 * rTip2)
        vg.stroke()
      end
    end
    vg.setLineCap("butt")
  end
end

function M.drawDaggerBurstFx(e, _fc, burstFrac, isEnr)
  if not e then return end
  local f = clamp01(burstFrac or 0)
  if f <= 0.01 then return end
  local enr = not not isEnr
  local R = e.radius or 38
  local expP = 1 - f
  local ringR = R * (0.80 + 1.30 * expP)

  vg.setStrokeColor(1, enr and 71 / 255 or 23 / 255, enr and 87 / 255 or 68 / 255, f * 0.85)
  vg.setLineWidth(3.2 * f + 0.8)
  vg.strokeCircle(0, -6, ringR, 30)

  vg.setStrokeColor(1, enr and 192 / 255 or 214 / 255, enr and 92 / 255 or 100 / 255, f * 0.72)
  vg.setLineWidth(1.4 * f + 0.4)
  vg.strokeCircle(0, -6, ringR * 0.90, 26)

  local r0 = R * (0.55 + 0.60 * expP)
  local r1 = r0 + 28 * f + 8
  vg.setLineCap("round")
  vg.setStrokeColor(1, 1, 1, f * 0.80)
  vg.setLineWidth(1.6 * f + 0.4)
  vg.beginPath()
  for k = 0, 11 do
    local a = k * (TAU / 12)
    local ca, sa = cos(a), sin(a)
    vg.moveTo(ca * r0, -6 + sa * r0)
    vg.lineTo(ca * r1, -6 + sa * r1)
  end
  vg.stroke()
  vg.setLineCap("butt")
end

-- ============================================================================
-- 4. Master Dash Renderer Entry Point (called in world-local space at e.x, e.y)
-- ============================================================================
function M.drawDash(e, fc)
  if not e then return end
  local isEnr = not not e.isEnraged
  local R = e.radius or 38
  local ang = e.mistAngle or (((e.facing or 1) >= 0) and 0 or PI)
  local spdFrac = max(0.55, min(1.25, e.mistSpeedFrac or 1.0))
  local stretch = 0.90 + 0.16 * spdFrac
  local dashP = (e.mistDashProgress ~= nil) and clamp01(e.mistDashProgress) or 0.5
  local isDissolving = dashP < 0.24
  local lanceScaleX, lanceAlpha = 1.0, 1.0
  local dFrac, dissolve = 1.0, 0.0
  if isDissolving then
    dFrac = dashP / 0.24
    dissolve = 1 - dFrac
    local smooth = dFrac * dFrac * (3 - 2 * dFrac)
    lanceScaleX = 0.72 + 0.28 * smooth
    lanceAlpha = 0.52 + 0.48 * smooth
  end

  if e._isShadowPass == true then
    vg.push()
    vg.rotate(ang)
    drawSwarmLayer(fc, isEnr, stretch, false)
    drawWingedMantle(R, stretch, fc, isEnr)
    drawSwarmLayer(fc, isEnr, stretch, true)
    vg.pop()
    vg.setFillGradient(nil)
    vg.setStrokeGradient(nil)
    return
  end

  -- 1. World-local feathered mist trail & shedding micro-bats (behind body)
  M.drawMistTrail(e, fc, isEnr)

  -- 2. Soft ground contact shadow streak offset beneath floating mist lance
  vg.push()
  vg.translate(0, 18)
  vg.rotate(ang)
  vg.scale(1.55 * stretch * lanceScaleX, 0.42)
  vg.setFillGradient(setRad(G_GROUND_STREAK, 0, 0, 2, 0, 0, R))
  vg.fillCircle(0, 0, R, 14)
  vg.setFillGradient(nil)
  vg.pop()

  -- 3. Aerodynamic spearhead space aligned strictly to e.mistAngle
  vg.push()
  vg.rotate(ang)

  -- 3.0 Departure dissolution FX (0% -> 24%): launch burst ring + stretched cloak tearing into mist
  if isDissolving then
    local ringX = -R * (0.56 + 0.36 * dFrac)
    local ringRx = 14 + 22 * dFrac
    local ringRy = 34 + 30 * dFrac
    vg.push()
    vg.mulAlpha(dissolve * 0.85)
    vg.setStrokeColor(isEnr and 1 or 224 / 255, isEnr and 71 / 255 or 18 / 255, isEnr and 87 / 255 or 58 / 255, 0.90)
    vg.setLineWidth(2.6)
    vg.strokeEllipse(ringX, 0, ringRx, ringRy, 0, 24)
    vg.setStrokeColor(isEnr and "#ff9f43" or "#f1c40f")
    vg.setLineWidth(1.1)
    vg.strokeEllipse(ringX, 0, ringRx * 0.82, ringRy * 0.82, 0, 20)
    vg.pop()

    -- Stretched obsidian cloak silhouette tearing into 5 longitudinal mist bands
    vg.push()
    vg.translate(-R * 0.42 * dFrac, 0)
    vg.scale(1.0 + 0.92 * dFrac, 1.0 - 0.40 * dFrac)
    vg.mulAlpha(dissolve * 0.88)
    vg.setFillColor(isEnr and "#20030a" or "#0b0105")
    vg.beginPath()
    vg.moveTo(R * 0.48, 0)
    vg.lineTo(0, -R * 0.90)
    vg.lineTo(-R * 0.78, -R * 0.62)
    vg.lineTo(-R * 1.12, 0)
    vg.lineTo(-R * 0.78, R * 0.62)
    vg.lineTo(0, R * 0.90)
    vg.closePath()
    vg.fill()
    vg.setLineCap("round")
    vg.setStrokeColor(isEnr and 212 / 255 or 120 / 255, isEnr and 20 / 255 or 10 / 255, isEnr and 56 / 255 or 30 / 255, 0.72)
    vg.setLineWidth(2.8)
    vg.beginPath()
    for sBand = -2, 2 do
      local sy = sBand * 11
      local slen = 34 + (2 - abs(sBand)) * 12 + dFrac * 22
      vg.moveTo(-R * 0.15, sy)
      vg.lineTo(-R * 0.15 - slen, sy * 1.15)
    end
    vg.stroke()
    vg.setLineCap("butt")
    vg.pop()

    -- 4 burst bats erupting laterally from shoulders
    local rim = isEnr and "rgba(255, 118, 117, 0.78)" or "rgba(255, 78, 96, 0.62)"
    for b = 0, 3 do
      local side = (b % 2 == 0) and -1 or 1
      local tier = (b < 2) and 1 or 2
      local bx = -R * (tier == 1 and 0.10 or 0.45) + dFrac * (tier == 1 and 26 or 12)
      local by = side * ((tier == 1 and 24 or 36) + dFrac * 22)
      local bTilt = PI * 0.5 + side * (0.28 * dissolve)
      drawBat(bx, by, tier == 1 and 8.4 or 7.0, sin(fc * 0.75 + b * 1.7) * 4.8, bTilt, min(1, dissolve * 1.25), "#090105", "#ff1744", rim)
    end
  end

  vg.push()
  if lanceScaleX < 0.999 then vg.scale(lanceScaleX, 1.0) end
  if lanceAlpha < 0.999 then vg.mulAlpha(lanceAlpha) end

  -- 3A. Feathered outer displaced mist envelope (zero hard oval edge)
  vg.push()
  vg.translate(-R * 0.12 * stretch, 0)
  vg.scale(2.15 * stretch, 0.92)
  vg.setFillGradient(setRad(isEnr and G_PLUME_OUTER_ENR or G_PLUME_OUTER_NORMAL, 0, 0, 4, 0, 0, R))
  vg.fillCircle(0, 0, R, 16)
  vg.setFillGradient(nil)
  vg.pop()

  -- Back-layer swarm bats
  drawSwarmLayer(fc, isEnr, stretch, false)

  -- 3B. Gothic swept winged-cloak mantle
  drawWingedMantle(R, stretch, fc, isEnr)

  -- 3C. Inner arterial core, slipstream shearing lines & bow shockwave
  drawArterialCoreAndSlipstream(R, stretch, fc, isEnr)

  -- 3D. Recognizable vampiric crest (collar, crown, eyes & heart ember)
  drawVampiricCrest(R, stretch, ang, fc, isEnr)

  -- 3E. Front-layer swarm bats in arrowhead formation
  drawSwarmLayer(fc, isEnr, stretch, true)

  vg.pop()
  vg.pop()
  vg.setFillGradient(nil)
  vg.setStrokeGradient(nil)
end

return M
