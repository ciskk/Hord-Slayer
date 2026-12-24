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

function M.clearGroundCraters()
  for i = #M.groundCraters, 1, -1 do M.groundCraters[i] = nil end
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

function M.drawGroundCraters(viewLeft, viewRight, viewTop, viewBottom)
  drawRolandChargeGround(viewLeft, viewRight, viewTop, viewBottom)
  if not graphicsQuality.isGroundCracksEnabled() then return end
  for i = 1, #M.groundCraters do
    local c = M.groundCraters[i]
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

function M.drawIgnisStepGround(left, right, top, bottom)
  ignisUlt.drawIgnisStepGround(left, right, top, bottom)
end

return M
