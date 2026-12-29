-- Boss 5: Apófis, o Devorador das Dunas — Props Renderer (Ovoid Chitinous Eggs, Egg Shells & Sandstone Outcrops)
-- Zero-GC, strictly convex primitives, zero love.math.triangulate calls.

local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local mats = require("src.render.bosses.apophisMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local floor = math.floor
local PI = math.pi
local TAU = PI * 2

local P1 = mats.PALS.p1
local P2 = mats.PALS.p2
local PSTAG = mats.PALS.stagger
local clamp01 = mats.clamp01
local lerp = mats.lerp
local tracePolyN = mats.tracePolyN

-- Pre-allocated strictly convex polygon scratch buffers (zero-GC)
local QUAD = { 0, 0, 0, 0, 0, 0, 0, 0 }
local TRI  = { 0, 0, 0, 0, 0, 0 }

-- Pre-computed 20-vertex strictly convex biological ovoid (tapered apex 0.84, fuller base 1.16)
local EGG_N = 20
local EGG_UX = {}
local EGG_UY = {}
local EGG_POLY = {}
for k = 1, EGG_N do
  local theta = ((k - 1) / EGG_N) * TAU - PI * 0.5
  local s = sin(theta)
  local c = cos(theta)
  EGG_UX[k] = (1.0 + 0.16 * s) * c
  EGG_UY[k] = s
  EGG_POLY[k * 2 - 1] = 0
  EGG_POLY[k * 2] = 0
end

local function fillOvoidPoly(out, cx, cy, rx, ry)
  for k = 1, EGG_N do
    out[k * 2 - 1] = cx + EGG_UX[k] * rx
    out[k * 2] = cy + EGG_UY[k] * ry
  end
end

-- Pre-computed 9-vertex strictly convex lower cracked eggshell cup
local SHELL_N = 9
local SHELL_UX = {}
local SHELL_UY = {}
local SHELL_POLY = {}
for k = 1, SHELL_N do
  local u = (k - 1) / (SHELL_N - 1)
  local theta = (0.04 + u * 0.92) * PI
  local s = sin(theta)
  local c = cos(theta)
  SHELL_UX[k] = (1.0 + 0.16 * s) * c
  SHELL_UY[k] = s
  SHELL_POLY[k * 2 - 1] = 0
  SHELL_POLY[k * 2] = 0
end

local function fillShellCup(out, cx, cy, rx, ry)
  for k = 1, SHELL_N do
    out[k * 2 - 1] = cx + SHELL_UX[k] * rx
    out[k * 2] = cy + SHELL_UY[k] * ry
  end
end

-- Pre-compiled gradients (never allocate inside draw!)
local SHADOW_STOPS = vg.compileStops({
  { 0.00, "rgba(18, 9, 4, 0.56)" },
  { 0.62, "rgba(28, 14, 7, 0.28)" },
  { 1.00, "rgba(18, 9, 4, 0)" },
})
local EGG_F1_BODY_STOPS = vg.compileStops({
  { 0.00, "#f7e2b2" },
  { 0.36, "#cfa05b" },
  { 0.74, "#7d4b22" },
  { 1.00, "#3b1e0e" },
})
local EGG_F2_BODY_STOPS = vg.compileStops({
  { 0.00, "#6c4b86" },
  { 0.38, "#3a2549" },
  { 0.76, "#1f122a" },
  { 1.00, "#0e0715" },
})
local EGG_F1_CORE_STOPS = vg.compileStops({
  { 0.00, "rgba(255, 240, 178, 0.52)" },
  { 0.55, "rgba(242, 154, 48, 0.24)" },
  { 1.00, "rgba(242, 154, 48, 0)" },
})
local EGG_F2_CORE_STOPS = vg.compileStops({
  { 0.00, "rgba(200, 255, 203, 0.56)" },
  { 0.55, "rgba(68, 240, 92, 0.26)" },
  { 1.00, "rgba(68, 240, 92, 0)" },
})
local EGG_F1_GLOW_STOPS = vg.compileStops({
  { 0.00, "rgba(255, 212, 118, 0.54)" },
  { 0.55, "rgba(242, 148, 48, 0.20)" },
  { 1.00, "rgba(232, 140, 48, 0)" },
})
local EGG_F2_GLOW_STOPS = vg.compileStops({
  { 0.00, "rgba(180, 255, 192, 0.62)" },
  { 0.55, "rgba(68, 240, 92, 0.24)" },
  { 1.00, "rgba(68, 240, 92, 0)" },
})
local NEST_F1_STOPS = vg.compileStops({
  { 0.00, "rgba(56, 28, 12, 0.64)" },
  { 0.62, "rgba(104, 62, 28, 0.36)" },
  { 1.00, "rgba(128, 82, 38, 0)" },
})
local NEST_F2_STOPS = vg.compileStops({
  { 0.00, "rgba(16, 10, 22, 0.72)" },
  { 0.58, "rgba(38, 116, 54, 0.34)" },
  { 1.00, "rgba(28, 88, 42, 0)" },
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

local function setRadOff(stops, x0, y0, r0, x1, y1, r1)
  RAD_SCRATCH.x0, RAD_SCRATCH.y0 = x0, y0
  RAD_SCRATCH.x1, RAD_SCRATCH.y1 = x1, y1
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
  local baseCol = isP2 and P2.emeraldMid or "#ff9f43"
  local hotCol = isP2 and P2.emeraldCore or P1.studCore
  local pulse = urgent and (0.76 + 0.24 * sin(fc * 0.42)) or 0.90

  -- Dark ink bed ring (higher contrast against bright SANDWORM sand in F1)
  vg.setStrokeColor("#140b07", isP2 and 0.58 or 0.65)
  vg.setLineWidth(4.2)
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
    local arcSteps = max(2, floor(segs * progress + 0.5))
    local startA = -PI * 0.5
    local span = TAU * progress
    vg.setStrokeColor("#140b07", 0.92)
    vg.setLineWidth(4.4)
    vg.beginPath()
    for i = 0, arcSteps do
      local a = startA + (i / arcSteps) * span
      local px, py = cx + cos(a) * rx, cy + sin(a) * ry
      if i == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.stroke()
    vg.setStrokeColor(urgent and hotCol or baseCol, pulse)
    vg.setLineWidth(2.1)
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

  -- 0. Ground landing marker & parabolic flight droplets (FLYING only)
  if flying then
    local fMax = max(1, egg.flightMaxTimer or 28)
    local flightP = clamp01(1 - (egg.flightTimer or 0) / fMax)
    if egg.targetX ~= nil and egg.targetY ~= nil then
      local tx, ty = egg.targetX, egg.targetY + 4
      local mRx = r * lerp(1.32, 0.82, flightP)
      local mRy = mRx * 0.54
      local mAlpha = 0.26 + 0.38 * flightP
      local segs = detail and 20 or 14
      vg.beginPath()
      for i = 0, segs do
        local a = (i / segs) * TAU
        local px, py = tx + cos(a) * mRx, ty + sin(a) * mRy
        if i == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
      end
      vg.closePath()
      vg.setStrokeColor("#140b07", mAlpha * 0.90)
      vg.setLineWidth(3.0)
      vg.stroke()
      vg.setStrokeColor(isP2 and P2.emeraldBright or "#ff9f43", mAlpha)
      vg.setLineWidth(1.5)
      vg.stroke()
      -- Small inner landing dot
      vg.setFillColor(isP2 and P2.emeraldBright or "#ff9f43", mAlpha * 0.55)
      vg.fillEllipse(tx, ty, mRx * 0.20, mRy * 0.20, 0, 8)
    end
    if detail and egg.startX ~= nil and egg.targetX ~= nil then
      local sX, sY, sZ = egg.startX, egg.startY or ey, egg.startZ or 0
      local tX, tY = egg.targetX, egg.targetY or ey
      local arcH = egg.arcHeight or 96
      for k = 1, 3 do
        local uTrail = flightP - k * 0.075
        if uTrail > 0.02 then
          local dx = lerp(sX, tX, uTrail)
          local dy = lerp(sY, tY, uTrail)
          local dz = sZ * (1 - uTrail) + sin(uTrail * PI) * arcH
          local dr = r * (0.20 - k * 0.042)
          local da = 0.62 - k * 0.16
          vg.setFillColor(isP2 and P2.emeraldBright or P1.lit, da)
          vg.fillEllipse(dx, dy - dz, dr, dr * 0.85, 0, 8)
          vg.setStrokeColor(isP2 and P2.ink or P1.ink, da * 0.72)
          vg.setLineWidth(1.0)
          vg.stroke()
        end
      end
    end
  end

  -- 1. Ground contact shadow (shrinks softly with parabolic height)
  local shSc = max(0.42, 1.0 - elev / 170)
  local shRx = r * 1.06 * shSc
  local shRy = r * 0.48 * shSc
  vg.setFillGradient(setRad(SHADOW_STOPS, ex, ey + 5, 2, max(6, shRx)))
  vg.fillEllipse(ex, ey + 5, shRx, shRy, 0, detail and 16 or 10)
  vg.setFillGradient(nil)

  -- 2. Anchoring sand nest / ooze collar & countdown ring (landed eggs only)
  if not flying then
    vg.setFillGradient(setRad(isP2 and NEST_F2_STOPS or NEST_F1_STOPS, ex, ey + 5, 2, r * 1.04))
    vg.fillEllipse(ex, ey + 5, r * 0.98, r * 0.44, 0, detail and 16 or 10)
    vg.setFillGradient(nil)

    for ci = 0, 2 do
      local ca = 0.35 + ci * 1.22 + (seed % 0.7) * 0.55
      local cdx = cos(ca) * (r * 0.76)
      local cdy = 5 + sin(ca) * (r * 0.30)
      local crx = 2.6 + ((ci + floor(seed)) % 2) * 1.2
      vg.setFillColor(isP2 and P2.bellyMid or P1.bellyMid, 0.92)
      vg.fillEllipse(ex + cdx, ey + cdy, crx, crx * 0.58, ca * 0.4, 8)
      vg.setStrokeColor(isP2 and P2.ink or P1.ink, 0.78)
      vg.setLineWidth(1.0)
      vg.stroke()
    end

    drawCountdownRing(ex, ey + 5, r * 1.44, r * 0.78, hatchP, isP2, urgent, fc, detail)
  end

  -- 3. Ovoid chitinous body transform (organic pulse + rapid trembling in final 35%)
  local pulseRate = urgent and 0.48 or 0.16
  local pulse = sin(fc * pulseRate + seed)
  local shakeX = urgent and (sin(fc * 1.45 + seed * 1.9) * (1.2 + urgT * 2.4)) or 0
  local shakeY = urgent and (cos(fc * 1.72 + seed * 1.3) * (0.6 + urgT * 1.0)) or 0
  local scX = 1.0 + pulse * (urgent and 0.08 or 0.04)
  local scY = 1.0 - pulse * (urgent and 0.07 or 0.035)
  local rx = r * 0.69
  local ry = r * 1.00
  local cy = -r * 0.44
  local bx = ex + shakeX
  local by = ey - elev + shakeY

  -- Subtle glowing aura behind shell during final 35% (skipped in hitFlash & low)
  if not hitFlash and urgent and detail then
    local gR = r * (1.42 + urgT * 0.42)
    vg.setFillGradient(setRad(isP2 and EGG_F2_GLOW_STOPS or EGG_F1_GLOW_STOPS, bx, by + cy * 0.85, 2, gR))
    vg.fillEllipse(bx, by + cy * 0.85, gR * 0.84, gR * 1.06, 0, 14)
    vg.setFillGradient(nil)
  end

  vg.push()
  vg.translate(bx, by)
  if flying then
    local fSpin = ((egg.flightTimer or 0) * 0.09) + seed
    vg.rotate(sin(fSpin) * 0.42 + 0.18 * ((egg.flightTimer or 0) % 2 == 0 and 1 or -1))
  end
  vg.scale(scX, scY)
  vg.setLineJoin("round")
  vg.setLineCap("round")

  fillOvoidPoly(EGG_POLY, 0, cy, rx, ry)

  if hitFlash then
    vg.setFillColor("#ffffff")
    tracePolyN(EGG_POLY, EGG_N * 2)
    vg.fill()
  else
    -- 3D curved radial shell shading (off-center top-left highlight -> deep ventral edge)
    local gradStops = isP2 and EGG_F2_BODY_STOPS or EGG_F1_BODY_STOPS
    vg.setFillGradient(setRadOff(gradStops, -rx * 0.28, cy - ry * 0.36, 1.5, 0, cy + ry * 0.08, ry * 1.24))
    tracePolyN(EGG_POLY, EGG_N * 2)
    vg.fill()
    vg.setFillGradient(nil)

    -- Soft upper-left specular highlight oval
    vg.setFillColor(isP2 and "#a884c8" or "#fff4d4", isP2 and 0.24 or 0.36)
    vg.fillEllipse(-rx * 0.30, cy - ry * 0.40, rx * 0.24, ry * 0.16, -0.42, 10)

    -- Two curved chitinous growth seams wrapping smoothly around the ovoid belly
    local sLineA = isP2 and P2.ink or P1.seam
    local hLineA = isP2 and P2.bodyRidge or P1.ridge
    vg.beginPath()
    vg.moveTo(-rx * 0.80, cy - ry * 0.26)
    vg.quadraticCurveTo(0, cy - ry * 0.02, rx * 0.80, cy - ry * 0.26)
    vg.moveTo(-rx * 0.98, cy + ry * 0.22)
    vg.quadraticCurveTo(0, cy + ry * 0.48, rx * 0.98, cy + ry * 0.22)
    vg.setStrokeColor(sLineA, isP2 and 0.62 or 0.56)
    vg.setLineWidth(detail and 2.1 or 1.6)
    vg.stroke()

    if detail then
      vg.beginPath()
      vg.moveTo(-rx * 0.72, cy - ry * 0.30)
      vg.quadraticCurveTo(0, cy - ry * 0.07, rx * 0.72, cy - ry * 0.30)
      vg.moveTo(-rx * 0.88, cy + ry * 0.18)
      vg.quadraticCurveTo(0, cy + ry * 0.43, rx * 0.88, cy + ry * 0.18)
      vg.setStrokeColor(hLineA, isP2 and 0.42 or 0.52)
      vg.setLineWidth(1.0)
      vg.stroke()
    end

    -- Pulsing internal embryo/core glow inside shell cracks (hatchP > 0.35)
    if detail and hatchP > 0.35 then
      local coreT = clamp01((hatchP - 0.35) / 0.65)
      local corePulse = 0.60 + 0.40 * sin(fc * (urgent and 0.62 or 0.30) + seed)
      vg.push()
      vg.mulAlpha((0.35 + 0.65 * coreT) * corePulse)
      vg.setFillGradient(setRad(isP2 and EGG_F2_CORE_STOPS or EGG_F1_CORE_STOPS, 0, cy + ry * 0.04, 1.5, rx * 0.70))
      vg.fillEllipse(0, cy + ry * 0.04, rx * 0.62, ry * 0.56, 0, 12)
      vg.setFillGradient(nil)
      vg.pop()
    end

    -- Progressive organic fissure cracks contained inside the ovoid contour
    if hatchP > 0.12 then
      local cAlpha = 0.68 + 0.32 * urgT * (0.65 + 0.35 * sin(fc * 0.65 + seed))
      local cCol = isP2 and P2.emeraldBright or "#ff9f43"
      local coreCol = isP2 and P2.emeraldCore or P1.studCore
      vg.beginPath()
      vg.moveTo(-rx * 0.08, cy - ry * 0.78)
      vg.lineTo(rx * 0.14, cy - ry * 0.42)
      vg.lineTo(-rx * 0.16, cy - ry * 0.10)
      if hatchP > 0.45 then
        vg.lineTo(rx * 0.12, cy + ry * 0.24)
        vg.moveTo(rx * 0.14, cy - ry * 0.42)
        vg.lineTo(rx * 0.54, cy - ry * 0.20)
        vg.moveTo(-rx * 0.16, cy - ry * 0.10)
        vg.lineTo(-rx * 0.60, cy + ry * 0.08)
      end
      if hatchP > 0.72 then
        vg.moveTo(rx * 0.12, cy + ry * 0.24)
        vg.lineTo(rx * 0.58, cy + ry * 0.46)
        vg.moveTo(rx * 0.12, cy + ry * 0.24)
        vg.lineTo(-rx * 0.36, cy + ry * 0.58)
      end
      vg.setStrokeColor(isP2 and P2.ink or P1.ink, 0.94)
      vg.setLineWidth(3.2)
      vg.stroke()
      vg.setStrokeColor(cCol, cAlpha)
      vg.setLineWidth(1.7 + urgT * 0.7)
      vg.stroke()
      if detail and hatchP > 0.35 then
        vg.setStrokeColor(coreCol, cAlpha)
        vg.setLineWidth(0.85)
        vg.stroke()
      end
    end
  end

  -- Final crisp comic-ink outer silhouette matching the smooth 20-vertex ovoid
  vg.setStrokeColor(hitFlash and "#ffffff" or (isP2 and P2.ink or P1.ink))
  vg.setLineWidth(2.0)
  tracePolyN(EGG_POLY, EGG_N * 2)
  vg.stroke()

  vg.pop()

  -- 4. Subtle damaged HP bar placed cleanly 5px below countdown ring bottom
  if not flying and (egg.hp or 0) < (egg.maxHp or 1) and (egg.hp or 0) > 0 then
    local bw, bh = 32, 4
    local hbx = ex - bw * 0.5
    local hby = ey + 5 + r * 0.78 + 5
    local hpFrac = clamp01(egg.hp / max(1, egg.maxHp or 1))
    vg.setFillColor("#140b07", 0.92)
    vg.fillRect(hbx - 1, hby - 1, bw + 2, bh + 2)
    vg.setFillColor(isP2 and P2.emeraldBright or "#ff9f43", 0.96)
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

-- Residual broken eggshell cup left briefly on ground after hatch or destruction (zero-GC, strictly convex)
function M.drawEggShell(sh, _fc, mobAlpha)
  if not sh or not sh.active or (sh.life or 0) <= 0 then return end
  local fade = clamp01((sh.life or 0) / 45)
  local aMul = (mobAlpha or 1.0) * fade
  if aMul <= 0.008 then return end

  local sx, sy = sh.x or 0, sh.y or 0
  local isP2 = (sh.isPhase2 == true)
  local hatched = (sh.hatched == true)
  local seed = sh.seed or 0
  local rx = 11.5
  local ry = 13.5
  local cupY = -3.0
  local detail = not graphicsQuality.isPerformance()
  local inkCol = isP2 and P2.ink or P1.ink

  vg.push()
  vg.mulAlpha(aMul)
  vg.setLineJoin("round")
  vg.setLineCap("round")

  -- 1. Soft ground shadow / ooze puddle stain
  vg.setFillGradient(setRad(isP2 and NEST_F2_STOPS or NEST_F1_STOPS, sx, sy + 5, 2, 19))
  vg.fillEllipse(sx, sy + 5, 18.5, 8.2, 0, detail and 14 or 10)
  vg.setFillGradient(nil)

  -- 2. Outer curved lower eggshell cup (9-vertex strictly convex half-ovoid)
  fillShellCup(SHELL_POLY, sx, sy + cupY, rx, ry)
  vg.setFillGradient(setRadOff(isP2 and EGG_F2_BODY_STOPS or EGG_F1_BODY_STOPS, sx - 4, sy + cupY + 2, 1.5, sx, sy + cupY + 6, 15))
  tracePolyN(SHELL_POLY, SHELL_N * 2)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(inkCol, 0.92)
  vg.setLineWidth(1.6)
  tracePolyN(SHELL_POLY, SHELL_N * 2)
  vg.stroke()

  -- 3. Small upward rim fracture teeth (3 convex triangles along top lip)
  local rimY = sy + cupY + 1.6
  local outerCol = isP2 and P2.bodyBase or P1.mid
  local litCol = isP2 and P2.bodyLit or P1.lit
  for ti = 1, 3 do
    local tx0 = sx - rx * 0.92 + (ti - 1) * (rx * 0.62)
    local tx2 = tx0 + rx * 0.56
    local peakX = (tx0 + tx2) * 0.5 + (ti == 2 and -1.2 or 1.0)
    local peakY = rimY - ((ti == 2) and 5.2 or 3.6)
    TRI[1], TRI[2] = tx0, rimY
    TRI[3], TRI[4] = peakX, peakY
    TRI[5], TRI[6] = tx2, rimY
    vg.setFillColor((ti == 1) and litCol or outerCol)
    tracePolyN(TRI, 6)
    vg.fill()
    vg.setStrokeColor(inkCol, 0.88)
    vg.setLineWidth(1.2)
    tracePolyN(TRI, 6)
    vg.stroke()
  end

  -- 4. Dark hollow inner cavity ellipse (with faint emerald sheen when hatched in F2)
  vg.setFillColor(isP2 and P2.throatDeep or P1.throatDeep, 0.92)
  vg.fillEllipse(sx, rimY + 0.5, rx * 0.88, 3.8, 0, 12)
  if isP2 and hatched then
    vg.setFillColor(P2.emeraldBright, 0.34)
    vg.fillEllipse(sx, rimY + 0.7, rx * 0.52, 2.0, 0, 10)
  elseif hatched then
    vg.setFillColor("#ff9f43", 0.24)
    vg.fillEllipse(sx, rimY + 0.7, rx * 0.44, 1.8, 0, 10)
  end
  vg.setStrokeColor(inkCol, 0.85)
  vg.setLineWidth(1.2)
  vg.stroke()

  -- 5. Two small deterministic convex shell shards scattered beside the cup
  local side = ((floor(seed * 10) % 2) == 0) and 1 or -1
  for si = 1, 2 do
    local sAng = ((si == 1) and 0.42 or 2.48) * side + (seed % 0.5) * 0.4
    local sDist = (si == 1) and 16.5 or 14.0
    local cx = sx + cos(sAng) * sDist
    local cy = sy + 4.5 + sin(sAng) * (sDist * 0.42)
    local sw = (si == 1) and 5.2 or 4.0
    local shH = (si == 1) and 3.0 or 2.4
    vg.push()
    vg.translate(cx, cy)
    vg.rotate(sAng * 0.65)
    QUAD[1], QUAD[2] = -sw, -shH * 0.5
    QUAD[3], QUAD[4] =  sw * 0.6, -shH
    QUAD[5], QUAD[6] =  sw, shH * 0.7
    QUAD[7], QUAD[8] = -sw * 0.7, shH
    vg.setFillColor((si == 1) and litCol or outerCol)
    tracePolyN(QUAD, 8)
    vg.fill()
    vg.setStrokeColor(inkCol, 0.86)
    vg.setLineWidth(1.1)
    tracePolyN(QUAD, 8)
    vg.stroke()
    vg.pop()
  end

  vg.pop()
end

function M.drawEggShells(boss, fc, mobAlpha)
  if not boss then return end
  local shells = boss.eggShells
  if not shells or #shells == 0 then return end
  for i = 1, #shells do
    local sh = shells[i]
    if sh and sh.active and (sh.life or 0) > 0 then
      M.drawEggShell(sh, fc, mobAlpha)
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
