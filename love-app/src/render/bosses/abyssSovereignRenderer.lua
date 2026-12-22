-- love-app/src/render/bosses/abyssSovereignRenderer.lua
-- Master 1:1 GPU vector renderer for Boss 4: Soberano do Abismo (Abyss Sovereign).

local vg = require("src.render.vg")
local patterns = require("src.render.bosses.abyssSovereignPatterns")
local introDeath = require("src.render.bosses.abyssSovereignIntroDeath")

local M = {}

local math_sin = math.sin
local math_cos = math.cos
local math_min = math.min
local math_max = math.max
local math_floor = math.floor
local math_sqrt = math.sqrt
local math_atan2 = math.atan2
local PI = math.pi
local TAU = PI * 2

local D_5_4 = { 5, 4 }
local D_6_4 = { 6, 4 }
local D_6_5 = { 6, 5 }

local function clamp01(v)
  if v < 0 then return 0 elseif v > 1 then return 1 end
  return v
end

local introEase = introDeath.introEase

-- Pre-compiled static gradients (zero GC per frame)
local G_WING_STOPS = vg.compileStops({
  { 0.00, { 215/255, 200/255, 1.00, 0.75 } },
  { 0.50, { 180/255, 160/255, 1.00, 0.45 } },
  { 0.90, { 1.00, 1.00, 1.00, 0.85 } },
  { 1.00, { 215/255, 200/255, 1.00, 0 } },
})
local G_WING = vg.linearGradientCompiled(0, 0, 100, 0, G_WING_STOPS)

local G_SPIKE_STOPS = vg.compileStops({
  { 0.00, { 26/255, 24/255, 36/255, 1 } },
  { 0.50, { 11/255, 8/255, 20/255, 1 } },
  { 1.00, { 5/255, 2/255, 10/255, 1 } },
})
local G_SPIKE = vg.linearGradientCompiled(0, 0, 0, 48, G_SPIKE_STOPS)

local G_SPEC_STOPS = vg.compileStops({
  { 0.00, { 1, 1, 1, 0 } },
  { 0.35, { 1, 1, 1, 0.13 } },
  { 0.70, { 200/255, 240/255, 1, 0.07 } },
  { 1.00, { 1, 1, 1, 0 } },
})
local G_SPEC = vg.linearGradientCompiled(0, -10, 0, 10, G_SPEC_STOPS)

local G_IRIS_STOPS = vg.compileStops({
  { 0.00, { 87/255, 96/255, 111/255, 1 } },
  { 0.45, { 61/255, 67/255, 77/255, 1 } },
  { 0.85, { 34/255, 37/255, 44/255, 1 } },
  { 1.00, { 17/255, 18/255, 22/255, 1 } },
})
local G_IRIS = vg.radialGradientCompiled(0, -2, 1, 0, 0, 22, G_IRIS_STOPS)

local G_HALO_P1 = vg.radialGradientCompiled(0, 0, 34, 0, 0, 55, vg.compileStops({
  { 0.00, { 142/255, 68/255, 173/255, 0.18 } },
  { 0.65, { 108/255, 92/255, 231/255, 0.38 } },
  { 0.92, { 142/255, 68/255, 173/255, 0.82 } },
  { 1.00, { 1, 1, 1, 1 } },
}))
local G_HALO_P2 = vg.radialGradientCompiled(0, 0, 34, 0, 0, 55, vg.compileStops({
  { 0.00, { 232/255, 67/255, 147/255, 0.18 } },
  { 0.65, { 253/255, 121/255, 168/255, 0.40 } },
  { 0.92, { 232/255, 67/255, 147/255, 0.82 } },
  { 1.00, { 1, 1, 1, 1 } },
}))
local G_HALO_P3 = vg.radialGradientCompiled(0, 0, 34, 0, 0, 55, vg.compileStops({
  { 0.00, { 0, 206/255, 201/255, 0.20 } },
  { 0.65, { 9/255, 132/255, 227/255, 0.45 } },
  { 0.92, { 0, 206/255, 201/255, 0.85 } },
  { 1.00, { 1, 1, 1, 1 } },
}))
local G_HALO_IDLE = vg.radialGradientCompiled(0, 0, 34, 0, 0, 55, vg.compileStops({
  { 0.00, { 129/255, 236/255, 236/255, 0.12 } },
  { 0.65, { 168/255, 245/255, 1, 0.38 } },
  { 0.92, { 225/255, 250/255, 1, 0.85 } },
  { 1.00, { 1, 1, 1, 1 } },
}))

local G_CORE_P1 = vg.radialGradientCompiled(0, 0, 6, 0, 0, 38, vg.compileStops({
  { 0.00, { 5/255, 2/255, 12/255, 1 } },
  { 0.65, { 11/255, 6/255, 23/255, 1 } },
  { 1.00, { 21/255, 12/255, 38/255, 1 } },
}))
local G_CORE_P2 = vg.radialGradientCompiled(0, 0, 6, 0, 0, 38, vg.compileStops({
  { 0.00, { 16/255, 0, 8/255, 1 } },
  { 0.65, { 34/255, 0, 21/255, 1 } },
  { 1.00, { 56/255, 0, 36/255, 1 } },
}))
local G_CORE_P3 = vg.radialGradientCompiled(0, 0, 6, 0, 0, 38, vg.compileStops({
  { 0.00, { 0, 8/255, 8/255, 1 } },
  { 0.65, { 0, 20/255, 20/255, 1 } },
  { 1.00, { 0, 37/255, 37/255, 1 } },
}))
local G_CORE_IDLE = vg.radialGradientCompiled(0, 0, 6, 0, 0, 38, vg.compileStops({
  { 0.00, { 2/255, 1/255, 6/255, 1 } },
  { 0.65, { 6/255, 3/255, 16/255, 1 } },
  { 1.00, { 14/255, 8/255, 28/255, 1 } },
}))

local G_ANCHOR_GLOW = vg.radialGradientCompiled(0, 0, 6, 0, 0, 64, vg.compileStops({
  { 0.00, { 0, 206/255, 201/255, 0.50 } },
  { 0.50, { 142/255, 68/255, 173/255, 0.28 } },
  { 1.00, { 0, 0, 0, 0 } },
}))
local G_ANCHOR_HIT = vg.radialGradientCompiled(0, 0, 6, 0, 0, 64, vg.compileStops({
  { 0.00, { 1, 1, 1, 0.90 } },
  { 0.50, { 142/255, 68/255, 173/255, 0.28 } },
  { 1.00, { 0, 0, 0, 0 } },
}))
local G_ANCHOR_NEBULA = vg.radialGradientCompiled(0, 0, 1, 0, 0, 20, vg.compileStops({
  { 0.00, { 1, 1, 1, 1 } },
  { 0.30, { 0, 206/255, 201/255, 1 } },
  { 0.70, { 142/255, 68/255, 173/255, 1 } },
  { 1.00, { 5/255, 1/255, 10/255, 1 } },
}))
local G_ANCHOR_BAR = vg.linearGradientCompiled(-22, 0, 22, 0, vg.compileStops({
  { 0.00, { 0, 206/255, 201/255, 1 } },
  { 1.00, { 162/255, 155/255, 254/255, 1 } },
}))

-- Default 4 obsidian stars inside the void sphere
local DEFAULT_STARS = {
  { x = -0.42, y = -0.28, r = 1.1, speed = 0.018, phase = 0 },
  { x =  0.38, y = -0.35, r = 0.9, speed = 0.024, phase = 1.8 },
  { x = -0.25, y =  0.45, r = 1.2, speed = 0.015, phase = 3.4 },
  { x =  0.35, y =  0.32, r = 0.8, speed = 0.021, phase = 4.9 },
}

-- 4 downward crystalline spikes
local SPIKE_DEFS = {
  { x = -0.40, y = 0.70, len = 32, ang =  0.02, w = 6.5, phase = 0 },
  { x = -0.16, y = 0.80, len = 48, ang =  0.00, w = 8.5, phase = 1.57 },
  { x =  0.16, y = 0.80, len = 48, ang =  0.00, w = 8.5, phase = 3.14 },
  { x =  0.40, y = 0.70, len = 32, ang = -0.02, w = 6.5, phase = 4.71 },
}

-- 12 articulated limbs with 30° bilateral symmetry (odd 1-idx = VENTRAL, even 1-idx = DORSAL)
local LIMB_CONFIGS = {
  { baseAng = -PI * 0.50, segs = { { 18,  0.00 }, { 16,  0.02 }, { 15, -0.02 }, { 14,  0.00 } } }, -- 0 Ventral
  { baseAng = -PI / 3,    segs = { { 18,  0.06 }, { 16, -0.04 }, { 15,  0.08 }, { 14, -0.10 } } }, -- 1 Dorsal
  { baseAng = -PI / 6,    segs = { { 19,  0.05 }, { 17,  0.08 }, { 15, -0.06 }, { 14,  0.12 } } }, -- 2 Ventral
  { baseAng =  0.00,      segs = { { 19,  0.04 }, { 17,  0.10 }, { 15, -0.08 }, { 14,  0.14 } } }, -- 3 Dorsal
  { baseAng =  PI / 6,    segs = { { 18,  0.06 }, { 16, -0.04 }, { 15,  0.10 }, { 14, -0.16 } } }, -- 4 Ventral
  { baseAng =  PI / 3,    segs = { { 18,  0.04 }, { 16,  0.08 }, { 15, -0.06 }, { 14,  0.12 } } }, -- 5 Dorsal
  { baseAng =  PI * 0.50, segs = { { 20,  0.00 }, { 18,  0.02 }, { 16, -0.02 }, { 15,  0.00 } } }, -- 6 Ventral
  { baseAng =  PI * 2/3,  segs = { { 18, -0.04 }, { 16, -0.08 }, { 15,  0.06 }, { 14, -0.12 } } }, -- 7 Dorsal
  { baseAng =  PI * 5/6,  segs = { { 18, -0.06 }, { 16,  0.04 }, { 15, -0.10 }, { 14,  0.16 } } }, -- 8 Ventral
  { baseAng =  PI,        segs = { { 19, -0.04 }, { 17, -0.10 }, { 15,  0.08 }, { 14, -0.14 } } }, -- 9 Dorsal
  { baseAng = -PI * 5/6,  segs = { { 19, -0.05 }, { 17, -0.08 }, { 15,  0.06 }, { 14, -0.12 } } }, -- 10 Ventral
  { baseAng = -PI * 2/3,  segs = { { 18, -0.06 }, { 16,  0.04 }, { 15, -0.08 }, { 14,  0.10 } } }, -- 11 Dorsal
}

local function phaseEnergyRgb(ph)
  if ph == 3 then return 0, 206/255, 201/255 end
  if ph == 2 then return 1, 118/255, 117/255 end
  return 162/255, 155/255, 254/255
end

-- =========================================================================
-- 1. P3 SINGULARITY PLASMA WINGS (render.js:673-719)
-- =========================================================================
local function drawSingularityPlasmaWings(e, R, frameCount, idleBlend)
  local prevA = vg.getAlpha()
  local wingBreath = math_sin(frameCount * 0.08) * 8
  local wingFade = math_max(0.08, 1.0 - (idleBlend or 0) * 0.88)
  vg.push()
  vg.setAlpha(prevA * wingFade)
  for _, side in ipairs({ -1, 1 }) do
    for w = 0, 1 do
      local wingLen = R * (1.75 + w * 0.45) + wingBreath
      local wingAng = (w == 0 and -0.38 or -0.72) + math_sin(frameCount * 0.06 + w) * 0.08
      local rootX, rootY = R * 0.35, -R * 0.15
      local tipX = rootX + math_cos(wingAng) * wingLen
      local tipY = rootY + math_sin(wingAng) * wingLen
      local cpX = rootX + math_cos(wingAng + 0.3) * (wingLen * 0.55)
      local cpY = rootY + math_sin(wingAng + 0.3) * (wingLen * 0.55)

      vg.push()
      vg.scale(side, 1)
      G_WING.x0, G_WING.y0, G_WING.x1, G_WING.y1 = rootX, rootY, tipX, tipY
      vg.setStrokeGradient(G_WING)
      vg.setLineWidth(4.5 - w * 1.2)
      vg.beginPath()
      vg.moveTo(rootX, rootY)
      vg.quadraticCurveTo(cpX, cpY, tipX, tipY, 12)
      vg.stroke()
      vg.setStrokeGradient(nil)

      vg.setStrokeColor(1, 1, 1, 1)
      vg.setLineWidth(1.4)
      vg.stroke()
      vg.pop()
    end
  end
  vg.pop()
end

-- =========================================================================
-- 2. DOWNWARD CRYSTALLINE SPIKES (render.js:725-794)
-- =========================================================================
local function drawDownwardCrystallineSpikes(e, R, frameCount)
  local er, eg, eb = phaseEnergyRgb(e.phase or 1)
  for i = 1, 4 do
    local sp = SPIKE_DEFS[i]
    local sx = sp.x * R
    local curY = sp.y * R + math_sin(frameCount * 0.065 + sp.phase) * 1.8
    local tipX = sx + math_sin(sp.ang) * sp.len
    local tipY = curY + math_cos(sp.ang) * sp.len
    local perpX = math_cos(sp.ang) * (sp.w * 0.5)
    local perpY = -math_sin(sp.ang) * (sp.w * 0.5)

    G_SPIKE.x0, G_SPIKE.y0, G_SPIKE.x1, G_SPIKE.y1 = sx, curY, tipX, tipY
    vg.setFillGradient(G_SPIKE)
    vg.beginPath()
    vg.moveTo(sx - perpX, curY - perpY)
    vg.lineTo(tipX, tipY)
    vg.lineTo(sx + perpX, curY + perpY)
    vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)

    vg.setStrokeColor(224/255, 247/255, 250/255, 1)
    vg.setLineWidth(1.3)
    vg.stroke()

    vg.setStrokeColor(129/255, 236/255, 236/255, 0.75)
    vg.setLineWidth(0.9)
    vg.beginPath()
    vg.moveTo(sx, curY); vg.lineTo(tipX, tipY)
    vg.stroke()

    local sw, sh = sp.w * 1.35, 4.2
    vg.setFillColor(10/255, 9/255, 18/255, 1)
    vg.fillRect(sx - sw * 0.5, curY - sh * 0.5, sw, sh)
    vg.setStrokeColor(245/255, 246/255, 250/255, 1)
    vg.setLineWidth(1.0)
    vg.strokeRect(sx - sw * 0.5, curY - sh * 0.5, sw, sh)

    vg.setFillColor(er, eg, eb, 1)
    vg.fillCircle(sx, curY, 1.2, 8)
  end
end

-- =========================================================================
-- 3. 12 ARTICULATED CELESTIAL LIMBS (render.js:800-1126)
-- =========================================================================
local function drawCelestialLimbs(e, R, frameCount, isStaggered, isWindup, isCasting, introBloom, layer)
  if e.tentacleExtension ~= nil and e.tentacleExtension <= 0.001 then return end
  introBloom = introBloom or 1
  layer = layer or "ALL"

  local time = frameCount * 0.04
  local isIdle = (e.actionState == "IDLE")
  local waveAmp = isIdle and 0.025 or (isStaggered and 0.02 or (isWindup and 0.14 or 0.06))
  local baseA = vg.getAlpha()
  local ph = e.phase or 1
  local er, eg, eb = phaseEnergyRgb(ph)
  local idleB = e.idleBlend or 0
  local tipR, tipG, tipB, glowR, glowG, glowB
  if idleB > 0.4 then
    tipR, tipG, tipB = 129/255, 236/255, 236/255
    glowR, glowG, glowB = 0, 206/255, 201/255
  elseif ph == 2 then
    tipR, tipG, tipB = 1, 118/255, 117/255
    glowR, glowG, glowB = 232/255, 67/255, 147/255
  elseif ph == 3 then
    tipR, tipG, tipB = 1, 1, 1
    glowR, glowG, glowB = 0, 206/255, 201/255
  else
    tipR, tipG, tipB = 162/255, 155/255, 254/255
    glowR, glowG, glowB = 142/255, 68/255, 173/255
  end

  local tPhys = e.tentaclePhysics
  local tRetract = e.tentacleRetractProg

  for li = 1, 12 do
    local l0 = li - 1
    local isVentral = (l0 % 2 == 0)
    if (layer == "DORSAL" and isVentral) or (layer == "VENTRAL" and not isVentral) then
      -- skip
    else
      local limb = LIMB_CONFIGS[li]
      local growth = (introBloom == 1) and 1 or introEase((introBloom - l0 * 0.02) / 0.8)
      if growth > 0 then
        local limbExt = (e.tentacleExtension ~= nil) and e.tentacleExtension or 1.0
        if tRetract and tRetract > 0 then
          local stag = (l0 % 4) * 0.035
          local cp = clamp01((tRetract - stag) / (1.0 - 0.105))
          local le = (cp < 0.5) and (4 * cp * cp * cp) or (1 - ((-2 * cp + 2) ^ 3) * 0.5)
          limbExt = 1.0 - le
        end

        if limbExt > 0.005 then
          local lAlpha = baseA * growth * math_min(1.0, limbExt * 1.5)
          if layer == "DORSAL" then lAlpha = lAlpha * 0.86 end
          vg.push()
          vg.setAlpha(lAlpha)

          local anchorDist = R * (0.80 + 0.25 * limbExt)
          local currX = math_cos(limb.baseAng) * anchorDist
          local currY = math_sin(limb.baseAng) * anchorDist
          local curlDir = (l0 % 2 == 0) and 1 or -1
          local accumAng = limb.baseAng + (1 - growth) * 0.7 + (1 - limbExt) * 0.75 * curlDir
          local physLimb = tPhys and (tPhys[li] or tPhys[l0])
          local effG = growth * limbExt

          for si = 1, 4 do
            local s0 = si - 1
            local seg = limb.segs[si]
            local wave = math_sin(time * 0.9 + (isVentral and l0 or -l0) * 0.45 - s0 * 0.72) * waveAmp
            local pSeg = physLimb and (physLimb[si] or physLimb[s0])
            local inOff = pSeg and pSeg.angleOffset or 0
            accumAng = accumAng + seg[2] + inOff + wave + (1 - limbExt) * 0.28 * curlDir * si

            local nextX = currX + math_cos(accumAng) * seg[1] * effG
            local nextY = currY + math_sin(accumAng) * seg[1] * effG

            local segW = math_max(1.4, (6.2 - s0 * 0.95) * (0.35 + 0.65 * limbExt))
            local nextW = math_max(1.1, (6.2 - si * 0.95) * (0.35 + 0.65 * limbExt))

            local dx, dy = nextX - currX, nextY - currY
            local sLen = math_sqrt(dx * dx + dy * dy)
            if sLen < 0.001 then sLen = 1 end
            local nx, ny = -dy / sLen, dx / sLen
            local lSign = (ny < 0) and 1 or -1
            local lx, ly = nx * lSign, ny * lSign

            -- 1. Metallic base
            vg.setStrokeColor(24/255, 25/255, 35/255, 1)
            vg.setLineWidth(segW)
            vg.beginPath(); vg.moveTo(currX, currY); vg.lineTo(nextX, nextY); vg.stroke()

            -- 2. Shadow underside
            vg.setStrokeColor(8/255, 8/255, 15/255, 1)
            vg.setLineWidth(segW * 0.44)
            vg.beginPath()
            vg.moveTo(currX - lx * segW * 0.28, currY - ly * segW * 0.28)
            vg.lineTo(nextX - lx * nextW * 0.28, nextY - ly * nextW * 0.28)
            vg.stroke()

            -- 3. Polished silver top edge
            vg.setStrokeColor(245/255, 246/255, 250/255, 1)
            vg.setLineWidth(segW * 0.44)
            vg.beginPath()
            vg.moveTo(currX + lx * segW * 0.28, currY + ly * segW * 0.28)
            vg.lineTo(nextX + lx * nextW * 0.28, nextY + ly * nextW * 0.28)
            vg.stroke()

            -- 4. Specular wire
            vg.setStrokeColor(1, 1, 1, 1)
            vg.setLineWidth(math_max(0.6, segW * 0.16))
            vg.beginPath()
            vg.moveTo(currX + lx * segW * 0.36, currY + ly * segW * 0.36)
            vg.lineTo(nextX + lx * nextW * 0.36, nextY + ly * nextW * 0.36)
            vg.stroke()

            -- Central groove
            if (isWindup or isCasting) and s0 < 2 then
              local cp = 0.5 + math_sin(frameCount * 0.35 + l0 * 0.5) * 0.5
              vg.setStrokeColor(er, eg, eb, cp)
              vg.setLineWidth(math_max(0.8, segW * 0.22))
              vg.beginPath()
              vg.moveTo(currX + dx * 0.12, currY + dy * 0.12)
              vg.lineTo(currX + dx * 0.88, currY + dy * 0.88)
              vg.stroke()
            else
              vg.setStrokeColor(47/255, 54/255, 64/255, 1)
              vg.setLineWidth(math_max(0.7, segW * 0.20))
              vg.beginPath()
              vg.moveTo(currX + dx * 0.15, currY + dy * 0.15)
              vg.lineTo(currX + dx * 0.85, currY + dy * 0.85)
              vg.stroke()
            end

            -- Joints
            if s0 <= 1 then
              local tanX, tanY = math_cos(accumAng), math_sin(accumAng)
              local capLen = 6.2 - s0 * 0.85
              local capW = 7.4 - s0 * 0.95
              local r0x, r0y = currX - tanX * capLen * 0.45, currY - tanY * capLen * 0.45
              local l1x, l1y = currX + lx * capW, currY + ly * capW
              local f2x, f2y = currX + tanX * capLen * 0.85, currY + tanY * capLen * 0.85
              local s3x, s3y = currX - lx * capW * 0.88, currY - ly * capW * 0.88

              vg.setFillColor(220/255, 221/255, 225/255, 1)
              vg.beginPath(); vg.moveTo(r0x, r0y); vg.lineTo(l1x, l1y); vg.lineTo(f2x, f2y); vg.closePath(); vg.fill()
              vg.setStrokeColor(1, 1, 1, 1); vg.setLineWidth(1.0); vg.stroke()

              vg.setFillColor(14/255, 13/255, 22/255, 1)
              vg.beginPath(); vg.moveTo(r0x, r0y); vg.lineTo(s3x, s3y); vg.lineTo(f2x, f2y); vg.closePath(); vg.fill()
              vg.setStrokeColor(47/255, 54/255, 64/255, 1); vg.setLineWidth(0.8); vg.stroke()

              vg.setStrokeColor(245/255, 246/255, 250/255, 1); vg.setLineWidth(0.9)
              vg.beginPath(); vg.moveTo(r0x, r0y); vg.lineTo(f2x, f2y); vg.stroke()

              vg.setFillColor(10/255, 6/255, 20/255, 1)
              vg.fillCircle(currX, currY, 2.0 - s0 * 0.3, 8)
              vg.setFillColor(er, eg, eb, 1)
              vg.fillCircle(currX, currY, math_max(0.5, 1.1 - s0 * 0.2), 6)
            else
              local beadR = math_max(2.4, 4.4 - s0 * 0.6)
              vg.setStrokeColor(129/255, 236/255, 236/255, 0.35)
              vg.setLineWidth(1.8)
              vg.strokeCircle(currX, currY, beadR + 0.6, 10)

              vg.setFillColor(10/255, 6/255, 20/255, 1)
              vg.fillCircle(currX, currY, beadR, 10)

              vg.setStrokeColor(245/255, 246/255, 250/255, 1)
              vg.setLineWidth(1.1)
              vg.beginPath()
              vg.arc(currX, currY, beadR, PI * 0.9, PI * 2.1, false, 10)
              vg.stroke()

              vg.setFillColor(168/255, 245/255, 1, 0.85)
              vg.fillCircle(currX, currY, beadR * 0.42, 6)
            end

            -- Terminal stiletto needle
            if si == 4 then
              local tipAng = accumAng + 0.08
              local tipLen = 14 * effG
              local fx = nextX + math_cos(tipAng) * tipLen
              local fy = nextY + math_sin(tipAng) * tipLen
              local tNx, tNy = -math_sin(tipAng), math_cos(tipAng)
              local tSign = (tNy < 0) and 1 or -1
              local tlx, tly = tNx * tSign, tNy * tSign
              local bhw = 1.4 * math_max(0.35, limbExt)

              vg.setFillColor(245/255, 246/255, 250/255, 1)
              vg.beginPath(); vg.moveTo(fx, fy); vg.lineTo(nextX + tlx * bhw, nextY + tly * bhw); vg.lineTo(nextX, nextY); vg.closePath(); vg.fill()
              vg.setStrokeColor(1, 1, 1, 1); vg.setLineWidth(0.7); vg.stroke()

              vg.setFillColor(15/255, 14/255, 24/255, 1)
              vg.beginPath(); vg.moveTo(fx, fy); vg.lineTo(nextX - tlx * bhw, nextY - tly * bhw); vg.lineTo(nextX, nextY); vg.closePath(); vg.fill()
              vg.setStrokeColor(47/255, 54/255, 64/255, 1); vg.setLineWidth(0.6); vg.stroke()

              vg.setStrokeColor(1, 1, 1, 1); vg.setLineWidth(0.8)
              vg.beginPath(); vg.moveTo(nextX, nextY); vg.lineTo(fx, fy); vg.stroke()

              vg.setFillColor(glowR, glowG, glowB, 1)
              vg.fillCircle(fx, fy, 1.8, 8)
              vg.setFillColor(tipR, tipG, tipB, 1)
              vg.fillCircle(fx, fy, 1.0, 6)
            end

            currX, currY = nextX, nextY
          end
          vg.pop()
        end
      end
    end
  end
end

-- =========================================================================
-- 4. DOME FRACTURES (render.js:1133-1232)
-- =========================================================================
local function drawDomeFractures(R, hpRatio, frameCount, phase)
  local br, bg, bb
  if phase == 3 then br, bg, bb = 0, 206/255, 201/255
  elseif phase == 2 then br, bg, bb = 232/255, 67/255, 147/255
  else br, bg, bb = 162/255, 155/255, 254/255 end
  local pulse = math_sin(frameCount * 0.12) * 0.2 + 0.8

  local function strokeCracks(wBase, wCrit)
    vg.setLineWidth(wBase)
    -- Crack 1: Upper left
    vg.beginPath()
    vg.moveTo(0, -R * 0.2)
    vg.lineTo(-R * 0.35, -R * 0.45)
    vg.lineTo(-R * 0.42, -R * 0.65)
    if hpRatio < 0.50 then
      vg.lineTo(-R * 0.65, -R * 0.85)
      vg.moveTo(-R * 0.35, -R * 0.45)
      vg.lineTo(-R * 0.55, -R * 0.35)
    end
    vg.stroke()

    -- Crack 2: Lower right (< 60%)
    if hpRatio < 0.60 then
      vg.beginPath()
      vg.moveTo(R * 0.1, R * 0.1)
      vg.lineTo(R * 0.38, R * 0.35)
      vg.lineTo(R * 0.52, R * 0.55)
      if hpRatio < 0.35 then
        vg.lineTo(R * 0.72, R * 0.78)
        vg.moveTo(R * 0.38, R * 0.35)
        vg.lineTo(R * 0.60, R * 0.25)
      end
      vg.stroke()
    end

    -- Crack 3: Critical central shear (< 30%)
    if hpRatio < 0.30 then
      vg.setLineWidth(wCrit)
      vg.beginPath()
      vg.moveTo(-R * 0.1, -R * 0.75)
      vg.lineTo(R * 0.15, -R * 0.35)
      vg.lineTo(-R * 0.08, R * 0.15)
      vg.lineTo(R * 0.22, R * 0.65)
      vg.stroke()
    end
  end

  vg.setStrokeColor(br, bg, bb, 0.35 * pulse)
  strokeCracks(hpRatio < 0.20 and 4.6 or 3.0, 5.0)

  if hpRatio < 0.20 then vg.setStrokeColor(1, 1, 1, 1)
  elseif hpRatio < 0.40 then vg.setStrokeColor(1, 246/255, 169/255, 1)
  else vg.setStrokeColor(1, 1, 1, 0.85) end
  strokeCracks(hpRatio < 0.20 and 2.2 or 1.4, 2.4)

  if hpRatio < 0.30 then
    for s = 0, 2 do
      local sA = (frameCount * 0.25 + s * 2.1) % TAU
      local sD = R * 0.45 + math_sin(frameCount * 0.3 + s) * (R * 0.35)
      if s % 2 == 0 then vg.setFillColor(1, 1, 1, 1)
      else vg.setFillColor(241/255, 196/255, 15/255, 1) end
      vg.fillRect(math_cos(sA) * sD - 1.5, math_sin(sA) * sD - 1.5, 3, 3)
    end
  end
end

-- =========================================================================
-- 5. SACRED MANDALA VOID SPHERE (render.js:1238-1549)
-- =========================================================================
local function drawGothicArches(R, ar, ag, ab, aa)
  vg.setStrokeColor(ar, ag, ab, aa)
  vg.setLineWidth(1.0)
  vg.strokeCircle(0, 0, R * 1.18, 40)

  local outerR = R * 1.34
  local cpR = R * 0.98
  for a = 0, 15 do
    local a1 = a * TAU / 16
    local a2 = (a + 1) * TAU / 16
    local midA = (a1 + a2) * 0.5
    local p1x, p1y = math_cos(a1) * outerR, math_sin(a1) * outerR
    local p2x, p2y = math_cos(a2) * outerR, math_sin(a2) * outerR
    local cpx, cpy = math_cos(midA) * cpR, math_sin(midA) * cpR

    -- Sub-pixel prismatic refraction on upper arches
    if math_sin(midA) < 0.22 then
      vg.setLineWidth(0.8)
      vg.setStrokeColor(129/255, 236/255, 236/255, 0.24)
      vg.beginPath()
      vg.moveTo(p1x - 0.5, p1y - 0.4)
      vg.quadraticCurveTo(cpx - 0.5, cpy - 0.4, p2x - 0.5, p2y - 0.4, 8)
      vg.stroke()

      vg.setStrokeColor(224/255, 86/255, 253/255, 0.18)
      vg.beginPath()
      vg.moveTo(p1x + 0.5, p1y + 0.4)
      vg.quadraticCurveTo(cpx + 0.5, cpy + 0.4, p2x + 0.5, p2y + 0.4, 8)
      vg.stroke()

      vg.setStrokeColor(ar, ag, ab, aa)
      vg.setLineWidth(1.0)
    end

    vg.beginPath()
    vg.moveTo(p1x, p1y)
    vg.quadraticCurveTo(cpx, cpy, p2x, p2y, 8)
    vg.stroke()
  end
end

local function drawSacredMandalaVoidSphere(e, R, frameCount, isHit, isStaggered, phase, idleBlend)
  idleBlend = idleBlend or 0
  local haloR = R * 1.38
  local baseA = vg.getAlpha()

  -- Combat halo
  if idleBlend < 1.0 then
    local gHalo, rgr, rgg, rgb, rcr, rcg, rcb, ar, ag, ab, aa
    if phase == 2 then
      gHalo = G_HALO_P2
      rgr, rgg, rgb = 232/255, 67/255, 147/255
      rcr, rcg, rcb = 253/255, 121/255, 168/255
      ar, ag, ab, aa = 1, 121/255, 198/255, 0.55
    elseif phase == 3 then
      gHalo = G_HALO_P3
      rgr, rgg, rgb = 0, 206/255, 201/255
      rcr, rcg, rcb = 0, 206/255, 201/255
      ar, ag, ab, aa = 129/255, 236/255, 236/255, 0.65
    else
      gHalo = G_HALO_P1
      rgr, rgg, rgb = 142/255, 68/255, 173/255
      rcr, rcg, rcb = 162/255, 155/255, 254/255
      ar, ag, ab, aa = 162/255, 155/255, 254/255, 0.55
    end
    vg.push()
    vg.setAlpha(baseA * (1.0 - idleBlend))
    gHalo.r0, gHalo.r1 = R * 0.85, haloR
    vg.setFillGradient(gHalo)
    vg.fillCircle(0, 0, haloR, 44)
    vg.setFillGradient(nil)

    vg.setStrokeColor(rgr, rgg, rgb, 1)
    vg.setLineWidth(6.0)
    vg.strokeCircle(0, 0, haloR, 44)

    if isStaggered then vg.setStrokeColor(241/255, 196/255, 15/255, 1)
    else vg.setStrokeColor(rcr, rcg, rcb, 1) end
    vg.setLineWidth(3.2)
    vg.strokeCircle(0, 0, haloR, 44)

    if not isHit then
      drawGothicArches(R, ar, ag, ab, aa)
    end
    vg.pop()
  end

  -- Idle crystalline dome
  if idleBlend > 0 then
    vg.push()
    vg.setAlpha(baseA * idleBlend)
    G_HALO_IDLE.r0, G_HALO_IDLE.r1 = R * 0.85, haloR
    vg.setFillGradient(G_HALO_IDLE)
    vg.fillCircle(0, 0, haloR, 44)
    vg.setFillGradient(nil)

    vg.setStrokeColor(129/255, 236/255, 236/255, 1)
    vg.setLineWidth(6.0)
    vg.strokeCircle(0, 0, haloR, 44)

    vg.setStrokeColor(1, 1, 1, 1)
    vg.setLineWidth(3.2)
    vg.strokeCircle(0, 0, haloR, 44)

    if not isHit then
      drawGothicArches(R, 220/255, 250/255, 1, 0.70)
    end
    vg.pop()
  end

  -- Central obsidian void sphere
  local coreR = R * 0.96
  if isHit then
    vg.setFillColor(1, 1, 1, 1)
    vg.fillCircle(0, 0, coreR, 40)
  else
    local gCore = (idleBlend > 0.45) and G_CORE_IDLE
      or (phase == 2 and G_CORE_P2 or (phase == 3 and G_CORE_P3 or G_CORE_P1))
    gCore.r0, gCore.r1 = R * 0.15, coreR
    vg.setFillGradient(gCore)
    vg.fillCircle(0, 0, coreR, 40)
    vg.setFillGradient(nil)

    -- 4 drifting obsidian stars
    local stars = e.obsidianStars or DEFAULT_STARS
    local pox = -(e.smoothVx or 0) * 0.12
    local poy = -(e.smoothVy or 0) * 0.12
    local sr, sg, sb
    if idleBlend > 0.45 then sr, sg, sb = 168/255, 245/255, 1
    elseif phase == 2 then sr, sg, sb = 253/255, 121/255, 168/255
    elseif phase == 3 then sr, sg, sb = 0, 206/255, 201/255
    else sr, sg, sb = 162/255, 155/255, 254/255 end

    for s = 1, #stars do
      local st = stars[s]
      local da = frameCount * (st.speed or 0.018) + (st.phase or 0)
      local sx = (st.x or 0) * R + math_cos(da) * (R * 0.04) + pox
      local sy = (st.y or 0) * R + math_sin(da) * (R * 0.04) + poy
      local sa = 0.16 + math_sin(frameCount * 0.035 + (st.phase or 0)) * 0.12
      vg.setFillColor(sr, sg, sb, sa)
      vg.fillCircle(sx, sy, (st.r or 1) + 0.8, 8)
      vg.setFillColor(1, 1, 1, sa * 1.3)
      vg.fillCircle(sx, sy, (st.r or 1) * 0.5, 6)
    end

    -- Upper convex glass specular
    local specY, specW, specH = -R * 0.46, R * 0.56, R * 0.16
    G_SPEC.y0, G_SPEC.y1 = specY - specH, specY + specH
    vg.setFillGradient(G_SPEC)
    vg.fillEllipse(0, specY, specW, specH, 0, 24)
    vg.setFillGradient(nil)

    vg.setStrokeColor(1, 1, 1, 0.20)
    vg.setLineWidth(1.1)
    vg.beginPath()
    vg.arc(0, -R * 0.16, R * 0.74, -PI * 0.76, -PI * 0.24, false, 18)
    vg.stroke()
  end

  -- Soft border
  if idleBlend > 0.45 then vg.setStrokeColor(168/255, 245/255, 1, 0.22)
  elseif phase == 2 then vg.setStrokeColor(253/255, 121/255, 168/255, 0.22)
  elseif phase == 3 then vg.setStrokeColor(0, 206/255, 201/255, 0.22)
  else vg.setStrokeColor(162/255, 155/255, 254/255, 0.22) end
  vg.setLineWidth(1.0)
  vg.strokeCircle(0, 0, coreR, 40)

  -- Asymmetric directional rim light
  if idleBlend > 0.45 then vg.setStrokeColor(225/255, 250/255, 1, 0.85)
  elseif phase == 2 then vg.setStrokeColor(1, 180/255, 220/255, 0.85)
  elseif phase == 3 then vg.setStrokeColor(180/255, 1, 1, 0.85)
  else vg.setStrokeColor(220/255, 210/255, 1, 0.85) end
  vg.setLineWidth(1.6)
  vg.beginPath()
  vg.arc(0, 0, coreR, -PI * 0.75, PI * 0.06, false, 20)
  vg.stroke()

  -- Top white specular rim arc
  vg.setStrokeColor(1, 1, 1, 1)
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.arc(0, 0, coreR, -PI * 0.58, -PI * 0.32, false, 12)
  vg.stroke()

  -- Progressive battle damage fractures
  local hpRatio = math_max(0, (e.hp or 0) / math_max(1, e.maxHp or 1))
  if hpRatio < 0.75 then
    drawDomeFractures(R, hpRatio, frameCount, phase)
  end
end

-- =========================================================================
-- 6. COLD OBSERVER EYE (render.js:1555-1737)
-- =========================================================================
local function drawColdObserverEye(e, R, frameCount, isStaggered, isWindup, isCasting, phase, idleBlend)
  idleBlend = idleBlend or 0
  local coreScale = isStaggered and 0.85 or (1.0 + (e.corePulse or 0) * 0.08)
  local breath = math_sin(frameCount * 0.08) * 0.8
  local eyeW = 22 * coreScale + breath
  local openRatio = (e.eyeAperture ~= nil) and e.eyeAperture or math_max(0, 1.0 - idleBlend)

  if openRatio <= 0.08 then
    -- Closed sleeping eyelid
    vg.setStrokeColor(24/255, 21/255, 31/255, 1)
    vg.setLineWidth(3.4)
    vg.beginPath(); vg.moveTo(-eyeW * 0.95, 0); vg.quadraticCurveTo(0, 1.8, eyeW * 0.95, 0, 10); vg.stroke()

    vg.setStrokeColor(113/255, 128/255, 147/255, 1)
    vg.setLineWidth(1.5)
    vg.beginPath(); vg.moveTo(-eyeW * 0.88, -0.6); vg.quadraticCurveTo(0, 1.0, eyeW * 0.88, -0.6, 10); vg.stroke()

    vg.setStrokeColor(168/255, 245/255, 1, 0.85)
    vg.setLineWidth(1.0)
    vg.beginPath(); vg.moveTo(-eyeW * 0.65, 0); vg.quadraticCurveTo(0, 1.4, eyeW * 0.65, 0, 10); vg.stroke()
    return
  end

  local eyeH = math_max(0.6, (11.5 * coreScale + breath * 0.4) * openRatio)

  -- Double metallic frame
  vg.setStrokeColor(47/255, 54/255, 64/255, 1)
  vg.setLineWidth(3.0)
  vg.strokeEllipse(0, 0, eyeW + 2.5, eyeH + 2.0, 0, 26)
  vg.setStrokeColor(113/255, 128/255, 147/255, 1)
  vg.setLineWidth(1.2)
  vg.strokeEllipse(0, 0, eyeW + 1.2, eyeH + 1.0, 0, 26)

  -- Graphite metallic radial iris
  G_IRIS.r1 = math_max(2, eyeW)
  vg.setFillGradient(G_IRIS)
  vg.fillEllipse(0, 0, eyeW, eyeH, 0, 26)
  vg.setFillGradient(nil)

  local lr, lg, lb, gr, gg, gb
  if idleBlend > 0.4 then
    lr, lg, lb = 168/255, 245/255, 1
    gr, gg, gb = 129/255, 236/255, 236/255
  elseif phase == 2 then
    lr, lg, lb = 253/255, 121/255, 168/255
    gr, gg, gb = 232/255, 67/255, 147/255
  elseif phase == 3 then
    lr, lg, lb = 0, 206/255, 201/255
    gr, gg, gb = 0, 206/255, 201/255
  else
    lr, lg, lb = 162/255, 155/255, 254/255
    gr, gg, gb = 142/255, 68/255, 173/255
  end

  vg.setStrokeColor(gr, gg, gb, 0.35)
  vg.setLineWidth(2.0)
  vg.strokeEllipse(0, 0, eyeW, eyeH, 0, 26)
  vg.setStrokeColor(lr, lg, lb, 0.75)
  vg.setLineWidth(1.0)
  vg.strokeEllipse(0, 0, eyeW, eyeH, 0, 26)

  -- 12 radial iris striae
  vg.setStrokeColor(lr, lg, lb, 0.75 * 0.30)
  vg.setLineWidth(0.65)
  for st = 0, 11 do
    local sa = st * TAU / 12
    local ir = (st % 2 == 0) and 0.38 or 0.55
    vg.beginPath()
    vg.moveTo(math_cos(sa) * eyeW * 0.95, math_sin(sa) * eyeH * 0.95)
    vg.lineTo(math_cos(sa) * eyeW * ir, math_sin(sa) * eyeH * ir)
    vg.stroke()
  end

  -- Tracking pupil clamping
  local maxPx, maxPy = eyeW * 0.28, eyeH * 0.28
  local cpx = math_max(-maxPx, math_min(maxPx, e.pupilX or 0))
  local cpy = math_max(-maxPy, math_min(maxPy, e.pupilY or 0))

  if openRatio > 0.35 then
    vg.setStrokeColor(1, 1, 1, 0.72)
    vg.setLineWidth(1.4)
    vg.beginPath()
    vg.arc(cpx * 0.25, -1 + cpy * 0.15, eyeW * 0.72, -PI * 0.82, -PI * 0.18, false, 16)
    vg.stroke()
  end

  -- Vertical slit pupil
  local basePW = isWindup and 0.85 or (isCasting and 3.2 or (isStaggered and 4.6 or (idleBlend > 0.3 and 1.4 or 1.9)))
  local pW = math_max(0.4, basePW * openRatio)
  local pH = eyeH * (isWindup and 0.96 or 0.90)
  vg.setFillColor(0, 0, 0, 1)
  vg.fillEllipse(cpx, cpy, pW, pH, 0, 16)
  if isWindup then
    vg.setStrokeColor(lr, lg, lb, 0.75); vg.setLineWidth(0.6)
  else
    vg.setStrokeColor(0, 0, 0, 0.5); vg.setLineWidth(0.4)
  end
  vg.strokeEllipse(cpx, cpy, pW, pH, 0, 16)

  if openRatio > 0.40 then
    local gx = cpx + (cpx < 0 and 1.0 or -1.5)
    local gy = cpy - 2.0
    vg.setFillColor(1, 1, 1, 1)
    vg.fillCircle(gx, gy, 1.1, 8)
  end

  -- Nictitating predator membrane
  if (e.nictitatingProgress or 0) > 0 and openRatio > 0.35 then
    local nA = math_sin(e.nictitatingProgress * PI) * 0.70
    vg.setFillColor(10/255, 8/255, 18/255, nA)
    vg.fillEllipse(0, 0, eyeW, eyeH, 0, 24)
    local sweepX = (1 - e.nictitatingProgress * 2) * eyeW
    vg.setStrokeColor(168/255, 245/255, 1, nA * 0.85)
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(sweepX, -eyeH * 0.85)
    vg.lineTo(sweepX, eyeH * 0.85)
    vg.stroke()
  end
end

-- =========================================================================
-- 7. FULL BODY & AFTERIMAGES (render.js:2403-2445)
-- =========================================================================
local BODY_PARTS = {
  limbs = drawCelestialLimbs,
  spikes = drawDownwardCrystallineSpikes,
  dome = drawSacredMandalaVoidSphere,
  eye = drawColdObserverEye,
}

local function drawSovereignBody(e, frameCount, isAfterimage)
  local R = e.radius or 40
  local isStaggered = (e.actionState == "RECOVERY_STAGGER")
  local isWindup = (e.actionState == "WINDUP")
  local isCasting = (e.actionState == "CASTING")
  local idleBlend = e.idleBlend or 0
  local ph = e.phase or 1

  if ph == 3 and not isAfterimage then
    drawSingularityPlasmaWings(e, R, frameCount, idleBlend)
  end
  if not isAfterimage then
    drawCelestialLimbs(e, R, frameCount, isStaggered, isWindup, isCasting, 1, "DORSAL")
  end
  drawDownwardCrystallineSpikes(e, R, frameCount)
  drawSacredMandalaVoidSphere(e, R, frameCount, (e.hitFlash or 0) > 0, isStaggered, ph, idleBlend)
  if not isAfterimage then
    drawCelestialLimbs(e, R, frameCount, isStaggered, isWindup, isCasting, 1, "VENTRAL")
  end
  drawColdObserverEye(e, R, frameCount, isStaggered, isWindup, isCasting, ph, idleBlend)
end

local function drawCycloneAfterimages(e, frameCount)
  local imgs = e.cycloneAfterimages
  if not imgs or #imgs == 0 then return end
  local baseA = vg.getAlpha()
  local startIdx = math_max(1, #imgs - 5)
  for i = startIdx, #imgs, 3 do
    local img = imgs[i]
    if (img.alpha or 0) > 0 then
      vg.push()
      vg.translate(img.x or e.x or 0, img.y or e.y or 0)
      vg.rotate(img.spin or 0)
      vg.setAlpha(baseA * img.alpha * 0.25)
      drawSovereignBody(e, frameCount, true)
      vg.pop()
    end
  end
end

-- =========================================================================
-- 8. GROUND SEAL (render.js:2769-2808)
-- =========================================================================
local function drawGroundSeal(e, frameCount)
  local R = e.radius or 40
  local isStaggered = (e.actionState == "RECOVERY_STAGGER")
  local ph = e.phase or 1
  local idleB = e.idleBlend or 0
  local gPulse = math_sin(frameCount * 0.08) * 4
  local gRot = frameCount * 0.015

  local sr, sg, sb, sa, ir, ig, ib, ia
  if idleB > 0.05 then
    sr, sg, sb, sa = 129/255, 236/255, 236/255, 0.4 * (1 - idleB) + 0.38 * idleB
    ir, ig, ib, ia = 200/255, 245/255, 1, 0.35 * (1 - idleB) + 0.42 * idleB
  elseif isStaggered then
    sr, sg, sb, sa = 127/255, 140/255, 141/255, 0.4
    ir, ig, ib, ia = 189/255, 195/255, 199/255, 0.25
  elseif ph == 3 then
    sr, sg, sb, sa = 0, 206/255, 201/255, 0.4
    ir, ig, ib, ia = 129/255, 236/255, 236/255, 0.35
  elseif ph == 2 then
    sr, sg, sb, sa = 232/255, 67/255, 147/255, 0.4
    ir, ig, ib, ia = 232/255, 67/255, 147/255, 0.35
  else
    sr, sg, sb, sa = 142/255, 68/255, 173/255, 0.4
    ir, ig, ib, ia = 162/255, 155/255, 254/255, 0.35
  end

  local ex, ey = e.x or 0, e.y or 0
  local ox, oy = R * 1.6 + gPulse, R * 0.55 + gPulse * 0.35
  vg.push()
  vg.translate(ex, ey)

  vg.setStrokeColor(sr, sg, sb, sa)
  vg.setLineWidth(2)
  vg.strokeEllipse(0, R * 0.95, ox, oy, 0, 36)

  vg.setStrokeColor(ir, ig, ib, ia)
  vg.setLineWidth(1.5)
  vg.setLineDash(D_6_5)
  vg.strokeEllipse(0, R * 0.95, R * 1.35 + gPulse * 0.5, R * 0.45 + gPulse * 0.2, -gRot * 1.4, 32)
  vg.setLineDash(nil)

  for rn = 0, 7 do
    local ra = gRot + rn * TAU / 8
    local rx = math_cos(ra) * ox
    local ry = R * 0.95 + math_sin(ra) * oy
    vg.beginPath()
    vg.moveTo(rx, ry)
    vg.lineTo(rx + math_cos(ra) * 6, ry + math_sin(ra) * 3)
    vg.stroke()
  end
  vg.pop()
end

-- =========================================================================
-- 9. RIFT ANCHORS & HELICAL TETHERS (render.js:3545-3761)
-- =========================================================================
local function drawRiftAnchors(e, frameCount)
  local anchors = e.anchors
  if not anchors or #anchors == 0 then return end
  local ex, ey = e.x or 0, e.y or 0

  for i = 1, #anchors do
    local a = anchors[i]
    if a.active and not a.dead then
      local relX = (a.x or 0) - ex
      local relY = (a.y or 0) - ey
      local tetherAng = math_atan2(relY, relX)
      local perpX, perpY = -math_sin(tetherAng), math_cos(tetherAng)

      -- A. Helical energy tether
      vg.push()
      vg.translate(ex, ey)
      local pulseB = 0.25 + math_sin(frameCount * 0.1 + (i - 1)) * 0.1
      vg.setStrokeColor(0, 206/255, 201/255, pulseB)
      vg.setLineWidth(10)
      vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(relX, relY); vg.stroke()

      vg.setStrokeColor(162/255, 155/255, 254/255, 0.65)
      vg.setLineWidth(3.5)
      vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(relX, relY); vg.stroke()

      vg.setStrokeColor(1, 1, 1, 1)
      vg.setLineWidth(1.4)
      vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(relX, relY); vg.stroke()

      vg.setStrokeColor(0, 206/255, 201/255, 0.85)
      vg.setLineWidth(2)
      vg.beginPath()
      for s = 0, 18 do
        local t = s / 18
        local w = math_sin(t * PI * 4 - frameCount * 0.14 + (i - 1) * 2) * 9
        local wx, wy = relX * t + perpX * w, relY * t + perpY * w
        if s == 0 then vg.moveTo(wx, wy) else vg.lineTo(wx, wy) end
      end
      vg.stroke()

      for p = 0, 2 do
        local ft = (frameCount * 0.04 + (i - 1) * 0.33 + p * 0.33) % 1
        local fR = 2.5 + math_sin(frameCount * 0.2 + p) * 1
        if p == 0 then vg.setFillColor(1, 1, 1, 1)
        elseif p == 1 then vg.setFillColor(0, 210/255, 211/255, 1)
        else vg.setFillColor(232/255, 67/255, 147/255, 1) end
        vg.fillCircle(relX * (1 - ft), relY * (1 - ft), fR, 8)
      end
      vg.pop()

      -- B. Singularity anchor body
      vg.push()
      vg.translate(a.x or 0, a.y or 0)
      local isHit = (a.hitFlash or 0) > 0
      local aR = a.radius or 32
      local hpRatio = clamp01((a.hp or 0) / math_max(1, a.maxHp or 1))

      local auraR = math_max(2, aR * 2.0 + math_sin(frameCount * 0.12 + (i - 1) * 1.5) * 5)
      local gGlow = isHit and G_ANCHOR_HIT or G_ANCHOR_GLOW
      gGlow.r0, gGlow.r1 = aR * 0.2, auraR
      vg.setFillGradient(gGlow)
      vg.fillCircle(0, 0, auraR, 24)
      vg.setFillGradient(nil)

      -- Primary gyroscopic ring
      vg.push()
      vg.rotate(frameCount * 0.045 + (i - 1))
      if isHit then vg.setStrokeColor(1, 1, 1, 1)
      else vg.setStrokeColor(0, 206/255, 201/255, 0.8) end
      vg.setLineWidth(2.4)
      vg.strokeEllipse(0, 0, aR * 1.55, aR * 0.65, 0, 28)
      vg.setFillColor(1, 1, 1, 1)
      for k = 0, 2 do
        local ka = k * TAU / 3 + frameCount * 0.06
        vg.fillCircle(math_cos(ka) * aR * 1.55, math_sin(ka) * aR * 0.65, 2.5, 8)
      end
      vg.pop()

      -- Secondary counter-rotating ring
      vg.push()
      vg.rotate(-frameCount * 0.055 + (i - 1) * 1.3)
      if isHit then vg.setStrokeColor(1, 1, 1, 1)
      else vg.setStrokeColor(232/255, 67/255, 147/255, 0.7) end
      vg.setLineWidth(1.8)
      vg.setLineDash(D_5_4)
      vg.strokeEllipse(0, 0, aR * 1.3, aR * 0.5, 0, 26)
      vg.setLineDash(nil)
      vg.pop()

      -- 4 cryptographic diamond shards
      local shardD = aR * 0.88 + math_sin(frameCount * 0.14 + (i - 1)) * 3
      local shardRot = frameCount * 0.025 + (i - 1) * 0.8
      for s = 0, 3 do
        local sa = shardRot + s * PI * 0.5
        vg.push()
        vg.translate(math_cos(sa) * shardD, math_sin(sa) * shardD)
        vg.rotate(sa + PI * 0.5)
        if isHit then vg.setFillColor(1, 1, 1, 1)
        else vg.setFillColor(8/255, 1/255, 15/255, 1) end
        vg.beginPath(); vg.moveTo(0, -8); vg.lineTo(5.5, 0); vg.lineTo(0, 8); vg.lineTo(-5.5, 0); vg.closePath(); vg.fill()
        if isHit then vg.setStrokeColor(1, 1, 1, 1)
        elseif s % 2 == 0 then vg.setStrokeColor(0, 206/255, 201/255, 1)
        else vg.setStrokeColor(162/255, 155/255, 254/255, 1) end
        vg.setLineWidth(1.5)
        vg.stroke()
        vg.pop()
      end

      -- Cosmic singularity core
      local coreR = aR * 0.68
      if isHit then vg.setFillColor(1, 1, 1, 1)
      else vg.setFillColor(4/255, 0, 8/255, 1) end
      vg.fillCircle(0, 0, coreR, 24)
      if isHit then vg.setStrokeColor(1, 1, 1, 1)
      else vg.setStrokeColor(0, 206/255, 201/255, 1) end
      vg.setLineWidth(2.5)
      vg.strokeCircle(0, 0, coreR, 24)

      local innerP = math_sin(frameCount * 0.2 + (i - 1) * 2) * 2.2
      G_ANCHOR_NEBULA.r1 = math_max(2, coreR * 0.85)
      vg.setFillGradient(G_ANCHOR_NEBULA)
      vg.fillCircle(0, 0, math_max(2, coreR * 0.72 + innerP), 20)
      vg.setFillGradient(nil)

      vg.setFillColor(2/255, 0, 5/255, 1)
      vg.fillEllipse(0, 0, 2.8, math_max(1, coreR * 0.5 + innerP * 0.5), frameCount * 0.05, 12)

      if hpRatio < 0.45 or isHit then
        local spA = (frameCount * 0.35 + (i - 1) * 3) % TAU
        vg.setStrokeColor(232/255, 67/255, 147/255, 1)
        vg.setLineWidth(1.6)
        vg.beginPath()
        vg.moveTo(math_cos(spA) * coreR * 0.8, math_sin(spA) * coreR * 0.8)
        vg.lineTo(math_cos(spA) * aR * 1.45, math_sin(spA) * aR * 1.45)
        vg.stroke()
      end

      -- Runic HP bar
      local barW, barH, barY = 44, 5, -aR - 14
      vg.setFillColor(6/255, 4/255, 12/255, 0.9)
      vg.fillRect(-barW * 0.5 - 1, barY - 1, barW + 2, barH + 2)
      if hpRatio > 0 then
        vg.setFillGradient(G_ANCHOR_BAR)
        vg.fillRect(-barW * 0.5, barY, barW * hpRatio, barH)
        vg.setFillGradient(nil)
      end
      if isHit then vg.setStrokeColor(1, 1, 1, 1)
      else vg.setStrokeColor(0, 206/255, 201/255, 0.85) end
      vg.setLineWidth(1)
      vg.strokeRect(-barW * 0.5 - 1, barY - 1, barW + 2, barH + 2)
      vg.setFillColor(0, 206/255, 201/255, 1)
      vg.fillRect(-barW * 0.5 - 3, barY - 2, 2, barH + 4)
      vg.fillRect(barW * 0.5 + 1, barY - 2, 2, barH + 4)

      vg.pop()
    end
  end
end

-- =========================================================================
-- 10. STAGGER BAR (render.js:3839-3850)
-- =========================================================================
local function drawStaggerBar(e)
  local st = e.actionState
  if (st == "WINDUP" or st == "CASTING") and (e.staggerGauge or 0) > 0 then
    local R = e.radius or 40
    local barW, barH = 54, 5
    local ratio = clamp01(e.staggerGauge / math_max(1, e.maxStaggerGauge or 100))
    local bx, by = (e.x or 0) - barW * 0.5, (e.y or 0) - R - 18
    vg.setFillColor(10/255, 12/255, 16/255, 0.85)
    vg.fillRect(bx, by, barW, barH)
    vg.setFillColor(241/255, 196/255, 15/255, 1)
    vg.fillRect(bx, by, barW * ratio, barH)
    vg.setStrokeColor(1, 1, 1, 1)
    vg.setLineWidth(1)
    vg.strokeRect(bx, by, barW, barH)
  end
end

-- =========================================================================
-- MASTER ENTRY POINT
-- =========================================================================
function M.draw(e, frameCount, _world)
  if not e then return end
  frameCount = frameCount or 0
  local st = e.actionState

  vg.push()
  vg.setIdentity()

  -- 1. DEATH_COLLAPSE (4 Acts)
  if st == "DEATH_COLLAPSE" then
    introDeath.drawMajesticDeathCollapse(e, frameCount, BODY_PARTS)
    vg.pop()
    return
  end

  -- 2. SPAWN_INTRO (4 Acts)
  if st == "SPAWN_INTRO" then
    introDeath.drawMajesticSpawnIntro(e, frameCount, BODY_PARTS)
    vg.pop()
    return
  end

  -- 3. Arena-space & ground layers
  patterns.drawArenaPattern(e, frameCount)
  patterns.drawInexorableHarvest(e, frameCount)
  patterns.drawThresholdBeams(e, frameCount)
  patterns.drawThresholdBeamTelegraphs(e, frameCount)
  patterns.drawSpiralProjectiles(e, frameCount)

  drawGroundSeal(e, frameCount)
  patterns.drawHealingZones(e, frameCount)
  patterns.drawHorizonBarrier(e, frameCount)
  patterns.drawSingularityOrbs(e, frameCount)

  -- 4. Windups & Casting
  patterns.drawWindupsAndCasting(e, frameCount)

  -- 5. Phase Transition pre-detonation contraction & ripple
  local ex, ey = e.x or 0, e.y or 0
  local R = e.radius or 40
  local scaleFactor = 1.0
  if st == "PHASE_TRANSITION" and (e.transitionWindup or 0) > 0 then
    local wr = 1 - math_max(0, e.transitionWindup / 40)
    scaleFactor = 1.0 - 0.22 * math_sin(wr * PI)
    local ringR = math_max(10, 260 * (1 - wr))
    if e.phase == 2 then vg.setStrokeColor(232/255, 67/255, 147/255, 0.9)
    else vg.setStrokeColor(0, 206/255, 201/255, 0.9) end
    vg.setLineWidth(2.4)
    vg.setLineDash(D_6_4)
    vg.strokeCircle(ex, ey, ringR, 36)
    vg.setLineDash(nil)
  end

  local morph = e.phaseCinematic and (e.phaseCinematic.morphProgress or 0) or (e.transformationProgress or 0)
  if e.phaseCinematic and morph > 0.05 then
    local rippleA = math_sin(morph * PI) * 0.72
    if (e.phaseCinematic.phase or e.phase) == 3 then
      vg.setStrokeColor(0, 206/255, 201/255, rippleA)
    else
      vg.setStrokeColor(232/255, 67/255, 147/255, rippleA)
    end
    vg.setLineWidth(2.4)
    vg.strokeCircle(ex, ey, R * (0.8 + 1.2 * morph), 32)
    vg.setStrokeColor(1, 1, 1, rippleA * 0.8)
    vg.setLineWidth(1.2)
    vg.strokeCircle(ex, ey, R * (0.5 + 0.8 * morph), 28)
  end

  -- 6. Rift Anchors & Helical Tethers
  drawRiftAnchors(e, frameCount)

  -- 7. Cyclone Afterimages & Sovereign Body
  local isCyclone = (st == "CYCLONE_CHARGE")
  if isCyclone then
    drawCycloneAfterimages(e, frameCount)
  end

  vg.push()
  vg.translate(ex, ey)
  if scaleFactor ~= 1.0 then vg.scale(scaleFactor, scaleFactor) end
  if isCyclone then vg.rotate(e.cycloneSpinAngle or 0) end
  drawSovereignBody(e, frameCount, false)
  vg.pop()

  -- 8. Active Sovereign Attacks, Supernova Orbs & Stagger Bar
  patterns.drawActiveSovereignAttacks(e, frameCount)
  patterns.drawSupernovaOrbs(e, frameCount)
  drawStaggerBar(e)

  -- Ensure clean exit state
  vg.setFillGradient(nil)
  vg.setStrokeGradient(nil)
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)
  vg.pop()
end

return M
