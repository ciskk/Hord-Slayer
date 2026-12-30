-- Tectonic fissures, consecrated ground cracks, and Roland charge ground FX.
local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local rolandUlt = require("src.render.rolandUlt")
local ignisUlt = require("src.render.ignisUlt")
local kaelUlt = require("src.render.kaelUlt")

local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_pi = math.pi
local table_remove = table.remove

local M = {}

M.consecratedTrail = {}
M.rolandShockwaves = {}
M.groundCraters = {}

local MAX_SAND_SCARS = 10
local MAX_SCAR_CRACKS = 8
local SAND_SCAR_FADE_FRAMES = 240
local SAND_SCAR_YSCALE = 0.44
local SAND_SCAR_BED_STOPS = vg.compileStops({
  { 0.00, "rgba(36, 18, 8, 0.56)" },
  { 0.48, "rgba(68, 38, 16, 0.36)" },
  { 0.78, "rgba(116, 76, 38, 0.16)" },
  { 1.00, "rgba(116, 76, 38, 0)" },
})
local SAND_SCAR_BED_P2_STOPS = vg.compileStops({
  { 0.00, "rgba(22, 13, 20, 0.58)" },
  { 0.48, "rgba(48, 32, 34, 0.34)" },
  { 0.78, "rgba(82, 62, 54, 0.14)" },
  { 1.00, "rgba(82, 62, 54, 0)" },
})
local sandScarGrad = {
  type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1,
  stopCount = SAND_SCAR_BED_STOPS.stopCount,
  stops = SAND_SCAR_BED_STOPS.stops,
  colors = SAND_SCAR_BED_STOPS.colors,
  stopsId = SAND_SCAR_BED_STOPS.stopsId,
}
local sandScarGradP2 = {
  type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1,
  stopCount = SAND_SCAR_BED_P2_STOPS.stopCount,
  stops = SAND_SCAR_BED_P2_STOPS.stops,
  colors = SAND_SCAR_BED_P2_STOPS.colors,
  stopsId = SAND_SCAR_BED_P2_STOPS.stopsId,
}
local sandScarStamp = 0
M.sandScars = {}
for i = 1, MAX_SAND_SCARS do
  local cracks = {}
  for c = 1, MAX_SCAR_CRACKS do
    cracks[c] = { x0 = 0, y0 = 0, x1 = 0, y1 = 0, x2 = 0, y2 = 0, x3 = 0, y3 = 0, lw = 2.0, hasVein = false }
  end
  M.sandScars[i] = {
    active = false, x = 0, y = 0, radius = 70, isPhase2 = false, seed = 0,
    life = 0, maxLife = 810, crackCount = 7, stamp = 0, cracks = cracks,
  }
end

-- Boss 2 (Ignis Lithos) sculpted basalt craters/scars (Zero-GC pool mirroring sandScars)
local MAX_BASALT_SCARS = 10
local BASALT_SCAR_FADE_FRAMES = 180
local BASALT_SCAR_YSCALE = 0.46
local BASALT_SCAR_BED_STOPS = vg.compileStops({
  { 0.00, "rgba(12, 9, 18, 0.64)" },
  { 0.48, "rgba(26, 20, 34, 0.38)" },
  { 0.80, "rgba(44, 36, 54, 0.14)" },
  { 1.00, "rgba(44, 36, 54, 0)" },
})
local basaltScarGrad = {
  type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1,
  stopCount = BASALT_SCAR_BED_STOPS.stopCount,
  stops = BASALT_SCAR_BED_STOPS.stops,
  colors = BASALT_SCAR_BED_STOPS.colors,
  stopsId = BASALT_SCAR_BED_STOPS.stopsId,
}
local basaltScarStamp = 0
M.basaltScars = {}
for i = 1, MAX_BASALT_SCARS do
  local cracks = {}
  for c = 1, MAX_SCAR_CRACKS do
    cracks[c] = { x0 = 0, y0 = 0, x1 = 0, y1 = 0, x2 = 0, y2 = 0, x3 = 0, y3 = 0, lw = 1.8, hasEmber = false }
  end
  M.basaltScars[i] = {
    active = false, x = 0, y = 0, radius = 64, isPhase3 = false, seed = 0,
    life = 0, maxLife = 600, crackCount = 6, stamp = 0, cracks = cracks,
  }
end

local function pseudoRand(seed)
  local x = math_sin(seed) * 10000
  return x - math_floor(x)
end

function M.addConsecratedTrail(x, y, angle)
  if #M.consecratedTrail >= 14 then
    table_remove(M.consecratedTrail, 1)
  end
  M.consecratedTrail[#M.consecratedTrail + 1] = {
    x = x,
    y = y,
    angle = angle or 0,
    life = 46
  }
end

function M.addRolandShockwave(x, y, radius)
  if #M.rolandShockwaves >= 3 then
    table_remove(M.rolandShockwaves, 1)
  end
  M.rolandShockwaves[#M.rolandShockwaves + 1] = {
    x = x,
    y = y,
    radius = radius or 76,
    life = 26
  }
end

function M.clearRolandChargeEffects()
  for i = #M.consecratedTrail, 1, -1 do M.consecratedTrail[i] = nil end
  for i = #M.rolandShockwaves, 1, -1 do M.rolandShockwaves[i] = nil end
end

function M.clearSandScars()
  for i = 1, MAX_SAND_SCARS do
    local s = M.sandScars[i]
    s.active = false
    s.life = 0
    s.stamp = 0
  end
  sandScarStamp = 0
end

function M.getActiveSandScarCount()
  local cnt = 0
  for i = 1, MAX_SAND_SCARS do
    local s = M.sandScars[i]
    if s.active and s.life > 0 then
      cnt = cnt + 1
    end
  end
  return cnt
end

function M.addSandScar(x, y, radius, isPhase2, seed)
  local slot = nil
  local oldestStamp = math.huge
  local oldestSlot = M.sandScars[1]
  for i = 1, MAX_SAND_SCARS do
    local s = M.sandScars[i]
    if not s.active then
      slot = s
      break
    end
    if s.stamp < oldestStamp then
      oldestStamp = s.stamp
      oldestSlot = s
    end
  end
  if not slot then slot = oldestSlot end

  sandScarStamp = sandScarStamp + 1
  local sd = (seed ~= nil) and seed or sandScarStamp
  local r = math_max(32, math_min(120, radius or 72))
  local maxL = 720 + math_floor(pseudoRand(sd * 13.71 + 1.13) * 181)
  local crackCount = 6 + (math_floor(math_abs(sd)) % 3)
  local p2 = not not isPhase2

  slot.active = true
  slot.x = x or 0
  slot.y = y or 0
  slot.radius = r
  slot.isPhase2 = p2
  slot.seed = sd
  slot.life = maxL
  slot.maxLife = maxL
  slot.crackCount = crackCount
  slot.stamp = sandScarStamp

  local tau = math_pi * 2
  local stepAng = tau / crackCount
  local cracks = slot.cracks
  for c = 1, crackCount do
    local baseAng = (c - 1) * stepAng + (pseudoRand(sd * 7.17 + c * 3.11) - 0.5) * stepAng * 0.48
    local ca, sa = math_cos(baseAng), math_sin(baseAng)
    local px, py = -sa, ca
    local r0 = r * (0.20 + pseudoRand(sd * 5.03 + c * 1.91) * 0.12)
    local rEnd = r * (0.86 + pseudoRand(sd * 9.41 + c * 2.37) * 0.40)
    local r1 = r0 + (rEnd - r0) * 0.36
    local r2 = r0 + (rEnd - r0) * 0.70
    local zSign = (c % 2 == 0) and 1 or -1
    local z1 = zSign * (4.0 + pseudoRand(sd * 3.79 + c * 4.13) * 5.0)
    local z2 = -zSign * (3.5 + pseudoRand(sd * 6.23 + c * 5.09) * 5.5)
    local z3 = zSign * (2.0 + pseudoRand(sd * 2.97 + c * 6.31) * 3.5)

    local ck = cracks[c]
    ck.x0 = ca * r0
    ck.y0 = sa * r0 * SAND_SCAR_YSCALE
    ck.x1 = (ca * r1 + px * z1)
    ck.y1 = (sa * r1 + py * z1) * SAND_SCAR_YSCALE
    ck.x2 = (ca * r2 + px * z2)
    ck.y2 = (sa * r2 + py * z2) * SAND_SCAR_YSCALE
    ck.x3 = (ca * rEnd + px * z3)
    ck.y3 = (sa * rEnd + py * z3) * SAND_SCAR_YSCALE
    ck.lw = 1.65 + pseudoRand(sd * 11.29 + c * 1.47) * 1.1
    ck.hasVein = p2 and (c == 1 or c == 4 or (crackCount >= 7 and c == 7))
  end

  return slot
end

local function updateSandScars(dt60)
  for i = 1, MAX_SAND_SCARS do
    local s = M.sandScars[i]
    if s.active then
      s.life = s.life - dt60
      if s.life <= 0 then
        s.life = 0
        s.active = false
      end
    end
  end
end

function M.clearBasaltScars()
  for i = 1, MAX_BASALT_SCARS do
    local s = M.basaltScars[i]
    s.active = false
    s.life = 0
    s.stamp = 0
  end
  basaltScarStamp = 0
end

function M.addBasaltScar(x, y, radius, isPhase3, seed)
  local slot = nil
  local oldestStamp = math.huge
  local oldestSlot = M.basaltScars[1]
  for i = 1, MAX_BASALT_SCARS do
    local s = M.basaltScars[i]
    if not s.active then
      slot = s
      break
    end
    if s.stamp < oldestStamp then
      oldestStamp = s.stamp
      oldestSlot = s
    end
  end
  if not slot then slot = oldestSlot end

  basaltScarStamp = basaltScarStamp + 1
  local sd = (seed ~= nil) and seed or basaltScarStamp
  local r = math_max(28, math_min(110, radius or 62))
  local maxL = 540 + math_floor(pseudoRand(sd * 11.73 + 2.17) * 141)
  local crackCount = 5 + (math_floor(math_abs(sd)) % 3)

  slot.active = true
  slot.x = x or 0
  slot.y = y or 0
  slot.radius = r
  slot.isPhase3 = not not isPhase3
  slot.seed = sd
  slot.life = maxL
  slot.maxLife = maxL
  slot.crackCount = crackCount
  slot.stamp = basaltScarStamp

  local tau = math_pi * 2
  local stepAng = tau / crackCount
  local cracks = slot.cracks
  for c = 1, crackCount do
    local baseAng = (c - 1) * stepAng + (pseudoRand(sd * 7.17 + c * 3.11) - 0.5) * stepAng * 0.42
    local ca, sa = math_cos(baseAng), math_sin(baseAng)
    local px, py = -sa, ca
    local r0 = r * (0.16 + pseudoRand(sd * 5.03 + c * 1.91) * 0.10)
    local rEnd = r * (0.82 + pseudoRand(sd * 9.41 + c * 2.37) * 0.36)
    local r1 = r0 + (rEnd - r0) * 0.40
    local r2 = r0 + (rEnd - r0) * 0.72
    local zSign = (c % 2 == 0) and 1 or -1
    local z1 = zSign * (3.2 + pseudoRand(sd * 3.79 + c * 4.13) * 4.0)
    local z2 = -zSign * (2.6 + pseudoRand(sd * 6.23 + c * 5.09) * 3.8)
    local z3 = zSign * (1.8 + pseudoRand(sd * 2.97 + c * 6.31) * 2.6)

    local ck = cracks[c]
    ck.x0 = ca * r0
    ck.y0 = sa * r0 * BASALT_SCAR_YSCALE
    ck.x1 = (ca * r1 + px * z1)
    ck.y1 = (sa * r1 + py * z1) * BASALT_SCAR_YSCALE
    ck.x2 = (ca * r2 + px * z2)
    ck.y2 = (sa * r2 + py * z2) * BASALT_SCAR_YSCALE
    ck.x3 = (ca * rEnd + px * z3)
    ck.y3 = (sa * rEnd + py * z3) * BASALT_SCAR_YSCALE
    ck.lw = 1.65 + pseudoRand(sd * 11.29 + c * 1.47) * 0.95
    ck.hasEmber = (c % 2 == 1)
  end

  return slot
end

local function updateBasaltScars(dt60)
  for i = 1, MAX_BASALT_SCARS do
    local s = M.basaltScars[i]
    if s.active then
      s.life = s.life - dt60
      if s.life <= 0 then
        s.life = 0
        s.active = false
      end
    end
  end
end

function M.clearGroundCraters()
  for i = #M.groundCraters, 1, -1 do M.groundCraters[i] = nil end
  M.clearSandScars()
  M.clearBasaltScars()
  M.clearRolandChargeEffects()
end

local function updateRolandChargeEffects(dt60)
  for _, list in ipairs({ M.consecratedTrail, M.rolandShockwaves }) do
    for i = #list, 1, -1 do
      list[i].life = list[i].life - dt60
      if list[i].life <= 0 then
        table_remove(list, i)
      end
    end
  end
end

local function drawRolandChargeGround(left, right, top, bottom)
  if graphicsQuality.isGroundCracksEnabled() then
    for _, mark in ipairs(M.consecratedTrail) do
      if not left or not (mark.x + 40 < left or mark.x - 40 > right or mark.y + 40 < top or mark.y - 40 > bottom) then
        local age = 46 - mark.life
        local alpha = math_min(1, mark.life / 22)
        vg.push()
        vg.translate(mark.x, mark.y)
        vg.rotate(mark.angle)
        vg.mulAlpha(alpha)
        vg.setLineJoin("round")
        vg.setLineCap("round")

        local function buildCrack()
          vg.beginPath()
          vg.moveTo(-17, 0)
          vg.lineTo(-9, -3)
          vg.lineTo(-2, 2)
          vg.lineTo(7, -2)
          vg.lineTo(16, 0)
          vg.moveTo(-9, -3)
          vg.lineTo(-5, -9)
          vg.lineTo(-10, -15)
          vg.moveTo(7, -2)
          vg.lineTo(5, 7)
          vg.lineTo(11, 13)
        end

        vg.setStrokeColor("rgba(39, 27, 13, 0.65)")
        vg.setLineWidth(5)
        buildCrack()
        vg.stroke()

        vg.setStrokeColor("rgba(239, 178, 51, 0.4)")
        vg.setLineWidth(3)
        vg.stroke()

        vg.setStrokeColor("#ffdc83")
        vg.setLineWidth(1.3)
        vg.stroke()

        vg.setStrokeColor("#fff4d1")
        vg.setLineWidth(0.5)
        vg.stroke()

        if age < 20 then
          vg.setStrokeColor({ 1, 234 / 255, 178 / 255, 1 - age / 20 })
          vg.setLineWidth(1)
          vg.beginPath()
          for i = 0, 3 do
            local a = i * math_pi / 2 + 0.4
            local d = 3 + age * 0.65
            local px = math_cos(a) * d
            local py = math_sin(a) * d
            vg.moveTo(px, py)
            vg.lineTo(px + math_cos(a) * 2, py + math_sin(a) * 2)
          end
          vg.stroke()
        end
        vg.pop()
      end
    end
  end

  for _, wave in ipairs(M.rolandShockwaves) do
    local r = wave.radius + 18
    if not left or not (wave.x + r < left or wave.x - r > right or wave.y + r < top or wave.y - r > bottom) then
      rolandUlt.drawRolandShockwave(wave.x, wave.y, 26 - wave.life, wave.radius)
    end
  end
end

function M.generateGroundCracks(baseAngle, radius, count, isEvolved)
  baseAngle = baseAngle or 0
  local safeCount = math_max(1, math_min(6, count or 1))
  isEvolved = not not isEvolved

  local seed = (math_floor(baseAngle * 100 + 0.5) * 19 + math_floor((radius or 50) * 11 + 0.5) + safeCount * 7) % 10000
  local s = seed + 1
  local function rnd()
    s = s + 17.13
    return pseudoRand(s)
  end

  local baseR = (isEvolved and 24 or 18) + math_min(6, (safeCount - 1) * 2)
  local reachLength = isEvolved and 128 or (78 + (safeCount - 1) * 12)
  local fanSpread = isEvolved and 1.82 or 1.65
  local trunkCount = isEvolved and 11 or (7 + math_min(3, safeCount))

  local primaryCracks = {}
  local secondaryCracks = {}
  local crossLinks = {}
  local epicenterCracks = {}

  for t = 0, trunkCount - 1 do
    local relProgress = trunkCount > 1 and ((t / (trunkCount - 1)) - 0.5) or 0
    local trunkAng = baseAngle + relProgress * fanSpread + (rnd() - 0.5) * 0.12
    local centerFactor = 1 - math_abs(relProgress) * 0.30
    local len = reachLength * centerFactor * (0.85 + rnd() * 0.30)

    local segCount = isEvolved and 7 or (5 + (rnd() > 0.5 and 1 or 0))
    local startW = isEvolved and 2.8 or 2.1
    local nodes = { { x = 0, y = 0, width = startW } }

    local perpX = -math_sin(trunkAng)
    local perpY = math_cos(trunkAng)
    local dirX = math_cos(trunkAng)
    local dirY = math_sin(trunkAng)

    local curPerp = 0
    for n = 1, segCount do
      local stepProg = n / segCount
      local curDist = len * stepProg
      local zigSign = (n % 2 == 0) and 1 or -1
      curPerp = curPerp + zigSign * (3.0 + rnd() * 6.0) * (1 - stepProg * 0.3)
      nodes[#nodes + 1] = {
        x = dirX * curDist + perpX * curPerp,
        y = dirY * curDist + perpY * curPerp,
        width = math_max(0.4, startW * (1 - stepProg * 0.78))
      }
    end
    primaryCracks[#primaryCracks + 1] = nodes

    if segCount >= 4 and rnd() > 0.15 then
      local branchOriginIdx = 3 + math_floor(rnd() * (segCount - 3))
      local origin = nodes[branchOriginIdx]
      local bSign = rnd() > 0.5 and 1 or -1
      local bAng = trunkAng + bSign * (0.42 + rnd() * 0.35)
      local bLen = len * (0.32 + rnd() * 0.25)
      local bNodes = { { x = origin.x, y = origin.y, width = origin.width * 0.65 } }
      local bPerpX, bPerpY = -math_sin(bAng), math_cos(bAng)
      local bDirX, bDirY = math_cos(bAng), math_sin(bAng)

      local bSegs = 2 + (rnd() > 0.4 and 1 or 0)
      for bn = 1, bSegs do
        local bp = bn / bSegs
        local bDist = bLen * bp
        local bZig = ((bn % 2 == 0) and 1 or -1) * (2.0 + rnd() * 3.5)
        bNodes[#bNodes + 1] = {
          x = origin.x + bDirX * bDist + bPerpX * bZig,
          y = origin.y + bDirY * bDist + bPerpY * bZig,
          width = math_max(0.3, origin.width * 0.55 * (1 - bp * 0.75))
        }
      end
      secondaryCracks[#secondaryCracks + 1] = bNodes

      if rnd() > 0.45 and #bNodes >= 2 then
        local tOrigin = bNodes[#bNodes]
        local tAng = bAng + (rnd() > 0.5 and 0.5 or -0.5)
        local tLen = bLen * 0.35
        secondaryCracks[#secondaryCracks + 1] = {
          { x = tOrigin.x, y = tOrigin.y, width = 0.35 },
          { x = tOrigin.x + math_cos(tAng) * tLen, y = tOrigin.y + math_sin(tAng) * tLen, width = 0.2 }
        }
      end
    end

    if segCount >= 5 and rnd() > 0.35 then
      local branchOriginIdx = math_min(segCount, 4 + math_floor(rnd() * 2))
      local origin = nodes[branchOriginIdx]
      local bSign = rnd() > 0.5 and -1 or 1
      local bAng = trunkAng + bSign * (0.45 + rnd() * 0.30)
      local bLen = len * (0.22 + rnd() * 0.20)
      local bNodes = { { x = origin.x, y = origin.y, width = origin.width * 0.55 } }
      local bPerpX, bPerpY = -math_sin(bAng), math_cos(bAng)
      local bDirX, bDirY = math_cos(bAng), math_sin(bAng)

      for bn = 1, 2 do
        local bp = bn / 2
        local bDist = bLen * bp
        local bZig = ((bn % 2 == 0) and 1 or -1) * (1.8 + rnd() * 2.5)
        bNodes[#bNodes + 1] = {
          x = origin.x + bDirX * bDist + bPerpX * bZig,
          y = origin.y + bDirY * bDist + bPerpY * bZig,
          width = math_max(0.25, origin.width * 0.45 * (1 - bp * 0.75))
        }
      end
      secondaryCracks[#secondaryCracks + 1] = bNodes
    end
  end

  for t = 1, #primaryCracks - 1 do
    if rnd() > 0.25 then
      local crackA = primaryCracks[t]
      local crackB = primaryCracks[t + 1]
      local idxA = 2 + math_floor(rnd() * math_max(1, #crackA - 2))
      local idxB = math_min(#crackB, math_max(2, idxA + (rnd() > 0.5 and 1 or -1)))
      local pA = crackA[idxA]
      local pB = crackB[idxB]
      local midX = (pA.x + pB.x) * 0.5 + (rnd() - 0.5) * 4
      local midY = (pA.y + pB.y) * 0.5 + (rnd() - 0.5) * 4
      crossLinks[#crossLinks + 1] = {
        { x = pA.x, y = pA.y, width = 0.55 },
        { x = midX, y = midY, width = 0.45 },
        { x = pB.x, y = pB.y, width = 0.55 }
      }
    end
  end

  local epiCount = isEvolved and 10 or 8
  for m = 0, epiCount - 1 do
    local mAng = (m / epiCount) * math_pi * 2 + (rnd() - 0.5) * 0.35
    local mLen = baseR * (0.75 + rnd() * 0.70)
    local pX, pY = -math_sin(mAng), math_cos(mAng)
    local dX, dY = math_cos(mAng), math_sin(mAng)
    epicenterCracks[#epicenterCracks + 1] = {
      { x = 0, y = 0, width = 1.5 },
      { x = dX * mLen * 0.5 + pX * (rnd() - 0.5) * 2.5, y = dY * mLen * 0.5 + pY * (rnd() - 0.5) * 2.5, width = 0.9 },
      { x = dX * mLen + pX * (rnd() - 0.5) * 3.5, y = dY * mLen + pY * (rnd() - 0.5) * 3.5, width = 0.35 }
    }
  end

  return {
    baseR = baseR,
    reachLength = reachLength,
    primaryCracks = primaryCracks,
    secondaryCracks = secondaryCracks,
    crossLinks = crossLinks,
    epicenterCracks = epicenterCracks
  }
end

function M.addGroundCrater(x, y, angle, radius, count, isEvolved, damage)
  angle = angle or 0
  radius = radius or 50
  count = count or 1
  isEvolved = not not isEvolved
  damage = damage or 45

  local envMod = package.loaded["src.render.environment"]
  local isMonolithArena = envMod and envMod.getTheme and (envMod.getTheme() == "MONOLITH")
  if isMonolithArena then
    M.addBasaltScar(x, y, radius * 1.06, isEvolved, angle * 17 + (x or 0) * 0.13 + (y or 0) * 0.07)
  end

  for i = #M.groundCraters, 1, -1 do
    local existing = M.groundCraters[i]
    local dx = existing.x - x
    local dy = existing.y - y
    if dx * dx + dy * dy < 65 * 65 then
      existing.life = math_max(existing.life, 90)
      existing.maxLife = math_max(existing.maxLife, 90)
      existing.damage = math_max(existing.damage, damage)
      existing.radius = math_max(existing.radius, radius)
      existing.count = math_max(existing.count or 1, count)
      existing.isEvolved = existing.isEvolved or isEvolved
      existing.pulseTimer = 16
      return existing
    end
  end

  if #M.groundCraters >= 4 then
    table_remove(M.groundCraters, 1)
  end

  local craterLifetime = 115
  local entry = {
    x = x,
    y = y,
    angle = angle,
    radius = radius,
    count = count,
    isEvolved = isEvolved,
    damage = damage,
    isBasaltScar = isMonolithArena and (damage == 0),
    crackData = M.generateGroundCracks(angle, radius, count, isEvolved),
    life = craterLifetime,
    maxLife = craterLifetime,
    pulseTimer = 16,
    burnCooldown = 0
  }
  M.groundCraters[#M.groundCraters + 1] = entry
  return entry
end

-- Decoupled from enemy array mutation; accepts optional onBurnTick(crater, burnDmg) callback.
function M.updateGroundCraters(dt60, onBurnTick)
  ignisUlt.updateIgnisStepEffects(dt60)
  kaelUlt.updateKaelPhaseEffects(dt60)
  updateRolandChargeEffects(dt60)
  updateSandScars(dt60)
  updateBasaltScars(dt60)
  if #M.groundCraters == 0 then return end

  for i = #M.groundCraters, 1, -1 do
    local c = M.groundCraters[i]
    c.life = c.life - dt60
    if c.pulseTimer > 0 then c.pulseTimer = c.pulseTimer - dt60 end

    if c.life <= 0 then
      table_remove(M.groundCraters, i)
    else
      c.burnCooldown = (c.burnCooldown or 0) + dt60
      if c.burnCooldown >= 28 then
        c.burnCooldown = c.burnCooldown - 28
        local progress = 1 - (c.life / c.maxLife)
        if progress < 0.65 and c.damage > 0 and onBurnTick then
          local burnDmg = math_max(1, math_floor(c.damage * 0.08 + 0.5))
          onBurnTick(c, burnDmg)
        end
      end
    end
  end
end

function M.drawDetailedGroundCracks(crackData, progress, alpha, scale)
  if not crackData then return end
  scale = scale or 1.0
  local reach = math_min(1, math_min(1, progress / 0.07) ^ 0.55)

  vg.push()
  if scale ~= 1.0 then vg.scale(scale, scale) end
  vg.mulAlpha(alpha)
  vg.setStrokeColor("#000000")
  vg.setLineCap("round")
  vg.setLineJoin("miter")

  local function drawCrackGroup(list, r)
    for t = 1, #list do
      local nodes = list[t]
      local activeCount = math_max(2, math_floor(#nodes * r))
      for n = 1, activeCount - 1 do
        local p1, p2 = nodes[n], nodes[n + 1]
        if p1 and p2 then
          vg.setLineWidth(p1.width)
          vg.beginPath()
          vg.moveTo(p1.x, p1.y)
          vg.lineTo(p2.x, p2.y)
          vg.stroke()
        end
      end
    end
  end

  drawCrackGroup(crackData.primaryCracks, reach)
  drawCrackGroup(crackData.epicenterCracks, reach)
  if reach > 0.35 then
    local subReach = math_min(1, (reach - 0.35) / 0.65)
    drawCrackGroup(crackData.secondaryCracks, subReach)
  end
  if reach > 0.50 then
    local linkReach = math_min(1, (reach - 0.50) / 0.50)
    local activeLinks = math_floor(#crackData.crossLinks * linkReach)
    vg.setLineWidth(0.55)
    for c = 1, activeLinks do
      local link = crackData.crossLinks[c]
      vg.beginPath()
      vg.moveTo(link[1].x, link[1].y)
      vg.lineTo(link[2].x, link[2].y)
      vg.lineTo(link[3].x, link[3].y)
      vg.stroke()
    end
  end

  vg.pop()
end

function M.drawSandScars(viewLeft, viewRight, viewTop, viewBottom)
  if not graphicsQuality.isGroundCracksEnabled() then return end
  vg.setLineCap("round")
  vg.setLineJoin("round")
  for i = 1, MAX_SAND_SCARS do
    local s = M.sandScars[i]
    if s.active and s.life > 0 then
      local maxBound = s.radius * 1.38 + 20
      if not viewLeft or not (s.x + maxBound < viewLeft or s.x - maxBound > viewRight or s.y + maxBound < viewTop or s.y - maxBound > viewBottom) then
        local rawF = (s.life >= SAND_SCAR_FADE_FRAMES) and 1.0 or math_max(0, s.life / SAND_SCAR_FADE_FRAMES)
        local ageFrac = 1.0 - (s.life / math_max(1, s.maxLife or 810))
        local ageSoft = (ageFrac <= 0.50) and 1.0 or (1.0 - 0.28 * math_min(1.0, (ageFrac - 0.50) / 0.15))
        local fadeA = rawF * rawF * (3 - 2 * rawF) * ageSoft
        if fadeA > 0.01 then
          local rx = s.radius * 1.04
          local ry = rx * SAND_SCAR_YSCALE
          local grad = s.isPhase2 and sandScarGradP2 or sandScarGrad
          vg.push()
          vg.translate(s.x, s.y)
          vg.mulAlpha(fadeA)

          -- 1. Shaded oval sand depression (grounds cracks into sand)
          vg.push()
          vg.scale(1.0, SAND_SCAR_YSCALE)
          grad.r0, grad.r1 = 0, rx
          vg.setFillGradient(grad)
          vg.fillCircle(0, 0, rx, 20)
          vg.setFillGradient(nil)
          vg.pop()

          -- 2. Subtle depression rim arcs (upper shaded, lower beveled sand highlight)
          vg.setStrokeColor(s.isPhase2 and "#180e16" or "#241208", 0.28)
          vg.setLineWidth(1.5)
          vg.beginPath()
          vg.moveTo(-rx * 0.72, -ry * 0.12)
          for k = 1, 7 do
            local a = math_pi * (1.06 + (k / 7) * 0.88)
            vg.lineTo(math_cos(a) * rx * 0.74, math_sin(a) * ry * 0.76)
          end
          vg.stroke()

          vg.setStrokeColor(s.isPhase2 and "#9b846d" or "#e8c588", 0.22)
          vg.setLineWidth(1.2)
          vg.beginPath()
          vg.moveTo(rx * 0.70, ry * 0.12)
          for k = 1, 7 do
            local a = math_pi * (0.08 + (k / 7) * 0.84)
            vg.lineTo(math_cos(a) * rx * 0.72, math_sin(a) * ry * 0.74)
          end
          vg.stroke()

          -- 3. 6-8 softened beveled radial cracks anchored in depression
          local cracks = s.cracks
          for c = 1, s.crackCount do
            local ck = cracks[c]
            vg.setStrokeColor(s.isPhase2 and "#9b846d" or "#e8c588", s.isPhase2 and 0.24 or 0.30)
            vg.setLineWidth(ck.lw * 0.78)
            vg.beginPath()
            vg.moveTo(ck.x0 + 0.9, ck.y0 + 1.1)
            vg.lineTo(ck.x1 + 0.9, ck.y1 + 1.1)
            vg.lineTo(ck.x2 + 0.9, ck.y2 + 1.1)
            vg.lineTo(ck.x3 + 0.9, ck.y3 + 1.1)
            vg.stroke()

            vg.setStrokeColor(s.isPhase2 and "#180e16" or "#241208", s.isPhase2 and 0.54 or 0.56)
            vg.setLineWidth(ck.lw * 0.88)
            vg.beginPath()
            vg.moveTo(ck.x0, ck.y0)
            vg.lineTo(ck.x1, ck.y1)
            vg.lineTo(ck.x2, ck.y2)
            vg.lineTo(ck.x3, ck.y3)
            vg.stroke()

            -- 4. Restrained Phase 2 vitrified emerald veins (never competes with bile pools)
            if ck.hasVein then
              vg.setStrokeColor("#18a836", 0.18)
              vg.setLineWidth(2.2)
              vg.beginPath()
              vg.moveTo(ck.x0, ck.y0)
              vg.lineTo(ck.x1, ck.y1)
              vg.lineTo(ck.x2, ck.y2)
              vg.stroke()

              vg.setStrokeColor("#44f05c", 0.24)
              vg.setLineWidth(0.9)
              vg.beginPath()
              vg.moveTo(ck.x0, ck.y0)
              vg.lineTo(ck.x1, ck.y1)
              vg.lineTo(ck.x2, ck.y2)
              vg.stroke()
            end
          end

          vg.pop()
        end
      end
    end
  end
end

function M.drawBasaltScars(viewLeft, viewRight, viewTop, viewBottom)
  if not graphicsQuality.isGroundCracksEnabled() then return end
  vg.setLineCap("round")
  vg.setLineJoin("bevel")
  for i = 1, MAX_BASALT_SCARS do
    local s = M.basaltScars[i]
    if s.active and s.life > 0 then
      local maxBound = s.radius * 1.35 + 20
      if not viewLeft or not (s.x + maxBound < viewLeft or s.x - maxBound > viewRight or s.y + maxBound < viewTop or s.y - maxBound > viewBottom) then
        local rawF = (s.life >= BASALT_SCAR_FADE_FRAMES) and 1.0 or math_max(0, s.life / BASALT_SCAR_FADE_FRAMES)
        local ageFrac = 1.0 - (s.life / math_max(1, s.maxLife or 600))
        local coolEmber = math_max(0, 1.0 - ageFrac / 0.42)
        local fadeA = rawF * rawF * (3 - 2 * rawF)
        if fadeA > 0.01 then
          local rx = s.radius * 1.02
          local ry = rx * BASALT_SCAR_YSCALE
          vg.push()
          vg.translate(s.x, s.y)
          vg.mulAlpha(fadeA)

          vg.push()
          vg.scale(1.0, BASALT_SCAR_YSCALE)
          basaltScarGrad.r0, basaltScarGrad.r1 = 0, rx
          vg.setFillGradient(basaltScarGrad)
          vg.fillCircle(0, 0, rx, 18)
          vg.setFillGradient(nil)
          vg.pop()

          if coolEmber > 0.04 then
            vg.setFillColor(s.isPhase3 and "#d9341a" or "#7a1a12", 0.46 * coolEmber)
            vg.fillEllipse(0, 0, rx * 0.44, ry * 0.44, 0, 14)
            if coolEmber > 0.35 then
              vg.setFillColor("#ff9436", 0.42 * ((coolEmber - 0.35) / 0.65))
              vg.fillEllipse(0, 0, rx * 0.22, ry * 0.22, 0, 10)
            end
          end

          vg.setStrokeColor("#0c0912", 0.42)
          vg.setLineWidth(1.6)
          vg.beginPath()
          vg.moveTo(-rx * 0.72, -ry * 0.12)
          for k = 1, 6 do
            local a = math_pi * (1.06 + (k / 6) * 0.88)
            vg.lineTo(math_cos(a) * rx * 0.74, math_sin(a) * ry * 0.76)
          end
          vg.stroke()

          vg.setStrokeColor("#7d8999", 0.32)
          vg.setLineWidth(1.25)
          vg.beginPath()
          vg.moveTo(rx * 0.70, ry * 0.12)
          for k = 1, 6 do
            local a = math_pi * (0.08 + (k / 6) * 0.84)
            vg.lineTo(math_cos(a) * rx * 0.72, math_sin(a) * ry * 0.74)
          end
          vg.stroke()

          local cracks = s.cracks
          for c = 1, s.crackCount do
            local ck = cracks[c]
            vg.setStrokeColor("#7d8999", 0.22)
            vg.setLineWidth(ck.lw * 0.72)
            vg.beginPath()
            vg.moveTo(ck.x0 + 0.8, ck.y0 + 1.0); vg.lineTo(ck.x1 + 0.8, ck.y1 + 1.0)
            vg.lineTo(ck.x2 + 0.8, ck.y2 + 1.0); vg.lineTo(ck.x3 + 0.8, ck.y3 + 1.0)
            vg.stroke()

            vg.setStrokeColor("#0c0912", 0.68)
            vg.setLineWidth(ck.lw * 0.92)
            vg.beginPath()
            vg.moveTo(ck.x0, ck.y0); vg.lineTo(ck.x1, ck.y1)
            vg.lineTo(ck.x2, ck.y2); vg.lineTo(ck.x3, ck.y3)
            vg.stroke()

            if ck.hasEmber and coolEmber > 0.06 then
              vg.setStrokeColor(coolEmber > 0.50 and "#ff9436" or "#7a1a12", 0.58 * coolEmber)
              vg.setLineWidth(0.95)
              vg.beginPath()
              vg.moveTo(ck.x0, ck.y0); vg.lineTo(ck.x1, ck.y1); vg.lineTo(ck.x2, ck.y2)
              vg.stroke()
            end
          end

          vg.pop()
        end
      end
    end
  end
end

function M.drawGroundCraters(viewLeft, viewRight, viewTop, viewBottom)
  M.drawSandScars(viewLeft, viewRight, viewTop, viewBottom)
  M.drawBasaltScars(viewLeft, viewRight, viewTop, viewBottom)
  drawRolandChargeGround(viewLeft, viewRight, viewTop, viewBottom)
  if not graphicsQuality.isGroundCracksEnabled() then return end
  for i = 1, #M.groundCraters do
    local c = M.groundCraters[i]
    if not c.isBasaltScar then
      local reachLen = (c.crackData and c.crackData.reachLength) or c.radius or 60
      local maxBound = math_max(c.radius, reachLen) + 40
      if not viewLeft or not (c.x + maxBound < viewLeft or c.x - maxBound > viewRight or c.y + maxBound < viewTop or c.y - maxBound > viewBottom) then
        local progress = 1 - (c.life / c.maxLife)
        local fadeThreshold = 0.55
        local alpha = (progress < fadeThreshold) and 1.0 or math_max(0, (1 - progress) / (1 - fadeThreshold))
        vg.push()
        vg.translate(c.x, c.y)
        M.drawDetailedGroundCracks(c.crackData, progress, alpha, 1.0)
        vg.pop()
      end
    end
  end
end

function M.drawIgnisStepGround(left, right, top, bottom)
  ignisUlt.drawIgnisStepGround(left, right, top, bottom)
end

return M
