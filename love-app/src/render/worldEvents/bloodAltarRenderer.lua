-- Blood Altar Procedural World Renderer & Active HUD Countdown Bar
-- 1:1 parity with src/render/worldEvents/bloodAltarRenderer.js

local vg = require("src.render.vg")
local theme = require("src.ui.theme")
local i18n = require("src.core.i18n")

local M = {}

local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local sqrt = math.sqrt
local max = math.max
local min = math.min
local floor = math.floor
local ceil = math.ceil
local PI = math.pi
local TAU = PI * 2

local CRYSTAL_GLOW_STOPS = vg.compileStops({
  { 0.0, { 1.0, 56 / 255, 56 / 255, 0.8 } },
  { 0.5, { 214 / 255, 48 / 255, 49 / 255, 0.35 } },
  { 1.0, { 1.0, 56 / 255, 56 / 255, 0.0 } },
})

local CHALICE_GRAD_STOPS = vg.compileStops({
  { 0.0, { 56 / 255, 16 / 255, 24 / 255, 1.0 } }, -- #381018
  { 1.0, { 22 / 255, 5 / 255, 8 / 255, 1.0 } },   -- #160508
})

local GROUND_WARN_STOPS = vg.compileStops({
  { 0.0,  { 1.0, 23 / 255, 68 / 255, 0.32 } },
  { 0.65, { 214 / 255, 48 / 255, 49 / 255, 0.25 } },
  { 1.0,  { 1.0, 82 / 255, 82 / 255, 0.22 } },
})
local GROUND_CLIMAX_STOPS = vg.compileStops({
  { 0.0, { 243 / 255, 156 / 255, 18 / 255, 0.28 } },
  { 0.5, { 214 / 255, 48 / 255, 49 / 255, 0.24 } },
  { 1.0, { 1.0, 209 / 255, 102 / 255, 0.08 } },
})
local GROUND_NORMAL_STOPS = vg.compileStops({
  { 0.0, { 180 / 255, 20 / 255, 36 / 255, 0.18 } },
  { 0.6, { 120 / 255, 12 / 255, 24 / 255, 0.14 } },
  { 1.0, { 1.0, 56 / 255, 56 / 255, 0.08 } },
})

local crystalGlowTex = nil
local function getCrystalGlowTex()
  if crystalGlowTex then return crystalGlowTex end
  local sz = 64
  local imgData = love.image.newImageData(sz, sz)
  local half = sz * 0.5
  imgData:mapPixel(function(px, py)
    local dx = (px + 0.5 - half) / half
    local dy = (py + 0.5 - half) / half
    local d = sqrt(dx * dx + dy * dy)
    if d >= 1 then return 0, 0, 0, 0 end
    if d <= 0.5 then
      local t = d / 0.5
      local r = 1.0 + (214 / 255 - 1.0) * t
      local g = 56 / 255 + (48 / 255 - 56 / 255) * t
      local b = 56 / 255 + (49 / 255 - 56 / 255) * t
      local a = 0.8 + (0.35 - 0.8) * t
      return r, g, b, a
    end
    local t = (d - 0.5) / 0.5
    local a = 0.35 * (1 - t)
    return 214 / 255, 48 / 255, 49 / 255, a
  end)
  crystalGlowTex = love.graphics.newImage(imgData)
  crystalGlowTex:setFilter("linear", "linear")
  imgData:release()
  return crystalGlowTex
end

local ritualGroundTex = nil
local function getRitualGroundTex()
  if ritualGroundTex then return ritualGroundTex end
  local sz = 128
  local imgData = love.image.newImageData(sz, sz)
  local half = sz * 0.5
  imgData:mapPixel(function(px, py)
    local dx = (px + 0.5 - half) / half
    local dy = (py + 0.5 - half) / half
    local d = sqrt(dx * dx + dy * dy)
    if d >= 1 then return 1, 1, 1, 0 end
    local a
    if d <= 0.60 then
      a = 1.0 + (0.78 - 1.0) * (d / 0.60)
    else
      a = 0.78 + (0.38 - 0.78) * ((d - 0.60) / 0.40)
    end
    return 1, 1, 1, a
  end)
  ritualGroundTex = love.graphics.newImage(imgData)
  ritualGroundTex:setFilter("linear", "linear")
  imgData:release()
  return ritualGroundTex
end

local function roundRectCustomPath(x, y, w, h, tl, tr, br, bl)
  vg.beginPath()
  vg.moveTo(x + tl, y)
  vg.lineTo(x + w - tr, y)
  vg.quadraticCurveTo(x + w, y, x + w, y + tr, 6)
  vg.lineTo(x + w, y + h - br)
  vg.quadraticCurveTo(x + w, y + h, x + w - br, y + h, 6)
  vg.lineTo(x + bl, y + h)
  vg.quadraticCurveTo(x, y + h, x, y + h - bl, 6)
  vg.lineTo(x, y + tl)
  vg.quadraticCurveTo(x, y, x + tl, y, 6)
  vg.closePath()
end

local altarPedestalCanvas = nil
local function getAltarPedestalCanvas()
  if altarPedestalCanvas then return altarPedestalCanvas end
  local lg = love.graphics
  local c = lg.newCanvas(112, 80, { msaa = 0, dpiscale = 2 })
  c:setFilter("linear", "linear")
  local prevC = lg.getCanvas()
  local prevSh = lg.getShader()
  local prevSx, prevSy, prevSw, prevSh2 = lg.getScissor()
  local prevB, prevA = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setShader()
  lg.setCanvas({ c, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  vg.push()
  vg.setIdentity()
  vg.translate(56, 54)
  vg.setFillColor(0, 0, 0, 0.68)
  vg.fillEllipse(0, 8, 42, 18, 0, 28)
  -- Tier 1 Hex Plinth (36x20)
  vg.setFillColor("#140609")
  vg.setStrokeColor("#8e1b24")
  vg.setLineWidth(2.4)
  vg.beginPath()
  for i = 0, 5 do
    local a = (i * PI) / 3
    if i == 0 then vg.moveTo(cos(a) * 36, sin(a) * 20) else vg.lineTo(cos(a) * 36, sin(a) * 20) end
  end
  vg.closePath(); vg.fill(); vg.stroke()
  -- Tier 2 Pedestal (26x14, y - 6)
  vg.setFillColor("#22090e")
  vg.setStrokeColor("#c0392b")
  vg.setLineWidth(2.0)
  vg.beginPath()
  for i = 0, 5 do
    local a = (i * PI) / 3
    if i == 0 then vg.moveTo(cos(a) * 26, sin(a) * 14 - 6) else vg.lineTo(cos(a) * 26, sin(a) * 14 - 6) end
  end
  vg.closePath(); vg.fill(); vg.stroke()
  -- 4 Mini-Obelisk bases
  for o = 0, 3 do
    local oAng = (o * PI * 0.5) + PI * 0.25
    local ox, oy = cos(oAng) * 28, sin(oAng) * 16
    vg.setFillColor("#18070b")
    vg.setStrokeColor("#ff3838")
    vg.setLineWidth(1)
    vg.beginPath()
    vg.moveTo(ox - 3, oy); vg.lineTo(ox, oy - 14); vg.lineTo(ox + 3, oy)
    vg.closePath(); vg.fill(); vg.stroke()
  end
  -- Sacrificial Chalice + carved blood grooves
  vg.setFillGradient(vg.linearGradientCompiled(-15, -26, 15, 0, CHALICE_GRAD_STOPS))
  roundRectCustomPath(-15, -26, 30, 22, 5, 5, 2, 2)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor("#ff3838")
  vg.setLineWidth(1.6)
  vg.stroke()
  vg.setStrokeColor(1.0, 75 / 255, 75 / 255, 0.85)
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.moveTo(-9, -20); vg.lineTo(0, -10); vg.lineTo(9, -20)
  vg.moveTo(0, -22); vg.lineTo(0, -7)
  vg.stroke()
  vg.pop()
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  lg.setShader(prevSh)
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh2) else lg.setScissor() end
  lg.setBlendMode(prevB, prevA)
  lg.setColor(pr, pg, pb, pa)
  altarPedestalCanvas = c
  return altarPedestalCanvas
end

local groundGradScratch = {
  type = 2, x0 = 0, y0 = 0, r0 = 16, x1 = 0, y1 = 0, r1 = 190,
  stopCount = 3, stops = nil, colors = nil, stopsId = 0,
}

function M.draw(world, player, frameCount, fonts, cam)
  if not world or not world.activeBloodAltar or world.bossMode or world.currentBoss then return end
  local altar = world.activeBloodAltar
  local ax, ay = altar.x, altar.y
  if cam then
    local cullRad = (altar.ritualRadius or 190) + 120
    if ax + cullRad < cam.x or ax - cullRad > cam.x + (cam.camViewW or 1280)
      or ay + cullRad < cam.y or ay - cullRad > cam.y + (cam.camViewH or 720) then
      return
    end
  end
  local lg = love.graphics
  local fc = frameCount or 0
  local baseAlpha = (altar.fadeAlpha ~= nil) and altar.fadeAlpha or 1.0

  vg.push()
  vg.setAlpha(baseAlpha)

  -- 1. 190px Ritual Circle (ACTIVE or SPAWNED)
  if altar.state == "ACTIVE" or altar.state == "SPAWNED" then
    local isAct = (altar.state == "ACTIVE")
    local rad = altar.ritualRadius or 190
    local timeLeft = isAct and max(0, altar.timer or 0) or 10.0
    local maxT = max(1, altar.maxTimer or 10.0)
    local progressRatio = isAct and max(0, min(1, 1 - (timeLeft / maxT))) or 0
    local isClimax = isAct and timeLeft <= 3.0
    local isWarn = isAct and not not altar.isWarning
    local heartbeat = sin(fc * (isAct and (isClimax and 0.35 or 0.2) or 0.08))

    -- A. 3-stop deep radial ground gradient
    local bgPulse = heartbeat * (isAct and 0.04 or 0.015)
    local centerAlpha = isAct
      and (isWarn and (0.32 + sin(fc * 0.35) * 0.1) or (isClimax and (0.28 + bgPulse) or (0.18 + bgPulse)))
      or 0.06
    local edgeAlpha = isAct and (isWarn and 0.22 or 0.08) or 0.02

    -- A. Pre-baked zero-shader radial ground glow tinted by state
    local rgTex = getRitualGroundTex()
    local gTx, gTy = vg.transformPoint(ax, ay)
    local prevGSh = lg.getShader()
    if prevGSh then lg.setShader() end
    if isWarn then
      lg.setColor(1.0, 32 / 255, 68 / 255, centerAlpha * baseAlpha)
    elseif isClimax then
      lg.setColor(232 / 255, 118 / 255, 34 / 255, centerAlpha * baseAlpha)
    else
      lg.setColor(175 / 255, 24 / 255, 42 / 255, centerAlpha * baseAlpha)
    end
    local gSc = (rad * 2) / 128
    lg.draw(rgTex, gTx, gTy, 0, gSc, gSc, 64, 64)
    if prevGSh then lg.setShader(prevGSh) end
    lg.setColor(1, 1, 1, 1)

    -- B. Arcane Rings (72px, 134px), Rotating Octagram & 8 Rotated White-Bordered Diamond Runes
    local ringCol = isWarn and { 1.0, 56 / 255, 56 / 255, 0.45 }
      or (isAct and (isClimax and { 1.0, 209 / 255, 102 / 255, 0.45 } or { 1.0, 75 / 255, 75 / 255, 0.35 })
      or { 1.0, 56 / 255, 56 / 255, 0.18 })
    vg.setStrokeColor(ringCol)
    vg.setLineWidth(1.2)
    vg.strokeCircle(ax, ay, 72, 40)
    vg.strokeCircle(ax, ay, 134, 48)

    local starR = rad * 0.86
    vg.push()
    vg.translate(ax, ay)
    vg.rotate((altar.runesAngle or 0) * 0.4)
    vg.beginPath()
    for s = 0, 7 do
      local a1 = (s * TAU) / 8
      local a2 = ((s + 3) * TAU) / 8
      vg.moveTo(cos(a1) * starR, sin(a1) * starR)
      vg.lineTo(cos(a2) * starR, sin(a2) * starR)
    end
    vg.stroke()

    local runeFill = isWarn and "#ff5252" or (isClimax and "#ffd166" or "#ff4757")
    for r = 0, 7 do
      local rAng = (r * TAU) / 8
      vg.push()
      vg.translate(cos(rAng) * starR, sin(rAng) * starR)
      vg.rotate(rAng + PI * 0.5)
      vg.setFillColor(runeFill)
      vg.setStrokeColor("#ffffff")
      vg.setLineWidth(1)
      vg.beginPath()
      vg.moveTo(0, -5); vg.lineTo(4, 0); vg.lineTo(0, 5); vg.lineTo(-4, 0)
      vg.closePath()
      vg.fill()
      vg.stroke()
      vg.pop()
    end
    vg.pop()

    -- C. Diegetic 10s Alchemy Clock Arc (ACTIVE)
    if isAct then
      vg.setStrokeColor(0, 0, 0, 0.4)
      vg.setLineWidth(5)
      vg.strokeCircle(ax, ay, rad - 4, 56)

      vg.setStrokeColor(isClimax and "#ffd166" or (isWarn and "#ff1744" or "#ff4757"))
      vg.setLineWidth(4.5)
      vg.setLineCap("round")
      vg.beginPath()
      vg.arc(ax, ay, rad - 4, -PI * 0.5, -PI * 0.5 + TAU * progressRatio, false, 56)
      vg.stroke()
      vg.setLineCap("butt")
    end

    -- D. 64-Segment Wavy Perimeter + 8px Outer Halo Ring
    local borderCol = isWarn and "#ff1744" or (isAct and (isClimax and "#ffd166" or "#ff3838") or "rgba(231, 76, 60, 0.65)")
    vg.setStrokeColor(borderCol)
    vg.setLineWidth(isWarn and 4.5 or (isAct and (isClimax and 4.0 or 3.2) or 2.0))
    vg.beginPath()
    for s = 0, 64 do
      local sang = (s / 64) * TAU
      local wave = sin(sang * 14 + fc * 0.18) * (isAct and 2.5 or 1.2)
      local curR = rad + wave
      local wx, wy = ax + cos(sang) * curR, ay + sin(sang) * curR
      if s == 0 then vg.moveTo(wx, wy) else vg.lineTo(wx, wy) end
    end
    vg.closePath()
    vg.stroke()

    vg.setStrokeColor(isWarn and { 1.0, 23 / 255, 68 / 255, 0.5 } or (isAct and { 1.0, 56 / 255, 56 / 255, 0.3 } or { 1.0, 56 / 255, 56 / 255, 0.15 }))
    vg.setLineWidth(8)
    vg.strokeCircle(ax, ay, rad, 56)

    -- E. Out-of-bounds animated dashed tether + return arrow & <32px golden edge warning
    if player and isAct then
      local pdx, pdy = player.x - ax, player.y - ay
      local pdist = sqrt(pdx * pdx + pdy * pdy)
      if pdist > rad then
        vg.setStrokeColor("#ff1744")
        vg.setLineWidth(2.4)
        vg.setLineDash({ 8, 6 })
        vg.setLineDashOffset(-fc * 1.2)
        vg.beginPath()
        vg.moveTo(player.x, player.y)
        vg.lineTo(ax, ay)
        vg.stroke()
        vg.setLineDash(nil)

        local tAng = atan2(ay - player.y, ax - player.x)
        vg.push()
        vg.translate(player.x + cos(tAng) * 45, player.y + sin(tAng) * 45)
        vg.rotate(tAng)
        vg.setFillColor("#ff1744")
        vg.beginPath()
        vg.moveTo(8, 0); vg.lineTo(-6, -6); vg.lineTo(-2, 0); vg.lineTo(-6, 6)
        vg.closePath()
        vg.fill()
        vg.pop()
      elseif pdist > rad - 32 then
        local pAng = atan2(pdy, pdx)
        vg.setStrokeColor(1.0, 209 / 255, 102 / 255, 0.7)
        vg.setLineWidth(3.5)
        vg.beginPath()
        vg.arc(ax, ay, rad, pAng - 0.25, pAng + 0.25, false, 16)
        vg.stroke()
      end
    end
  end

  -- 2. 1500px Vertical Gradient God Ray + 400px Ascending Helix + White Core
  local isActState = (altar.state == "ACTIVE")
  local beamH = 1500
  local beamW = isActState and 44 or 28
  local alphaMult = isActState and 0.46 or 0.26

  local beamGrad = vg.linearGradient(ax, ay, ax, ay - beamH, {
    { 0.0,  { 1.0, 56 / 255, 56 / 255, alphaMult } },
    { 0.2,  { 231 / 255, 76 / 255, 60 / 255, alphaMult * 0.75 } },
    { 0.65, { 192 / 255, 57 / 255, 43 / 255, alphaMult * 0.3 } },
    { 1.0,  { 1.0, 56 / 255, 56 / 255, 0.0 } },
  })
  vg.setFillGradient(beamGrad)
  vg.fillRect(ax - beamW * 0.5, ay - beamH, beamW, beamH)
  vg.setFillGradient(nil)

  -- Sinuous ascending helix (0..400px, step 10)
  vg.setStrokeColor(1.0, 200 / 255, 200 / 255, alphaMult * 0.65)
  vg.setLineWidth(1.6)
  vg.beginPath()
  for yStep = 0, 400, 10 do
    local py = ay - yStep
    local px = ax + sin(py * 0.025 + fc * 0.08) * (beamW * 0.35)
    if yStep == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
  vg.stroke()

  -- Bright white vertical core
  vg.setStrokeColor(1, 1, 1, alphaMult * 0.9)
  vg.setLineWidth(2.0)
  vg.beginPath()
  vg.moveTo(ax, ay - 10)
  vg.lineTo(ax, ay - beamH * 0.6)
  vg.stroke()

  -- 3. Cached Two-Tier Obsidian Plinth, 4 Obelisks, Chalice + Live Flames & Blood Crystal
  vg.push()
  vg.translate(ax, ay)
  local pedC = getAltarPedestalCanvas()
  local pTx, pTy = vg.transformPoint(0, 0)
  local prevPSh = lg.getShader()
  local prevPB, prevPA = lg.getBlendMode()
  if prevPSh then lg.setShader() end
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(baseAlpha, baseAlpha, baseAlpha, baseAlpha)
  lg.draw(pedC, pTx, pTy, 0, 1, 1, 56, 54)
  lg.setBlendMode(prevPB, prevPA)
  if prevPSh then lg.setShader(prevPSh) end
  lg.setColor(1, 1, 1, 1)

  -- 4 animated crimson flames above the mini-obelisks
  vg.setFillColor("#ff7675")
  for o = 0, 3 do
    local oAng = (o * PI * 0.5) + PI * 0.25
    local ox, oy = cos(oAng) * 28, sin(oAng) * 16
    vg.fillCircle(ox, oy - 18 + sin(fc * 0.12 + o * 1.5) * 2, 2.4, 10)
  end

  -- Floating Blood Crystal (3-stop radial halo + faceted octahedron + bright 3D facet)
  local heartFloat = -38 + sin(fc * 0.08) * 3.5
  local heartPulse = 1.0 + sin(fc * (isActState and 0.22 or 0.09)) * 0.14
  vg.push()
  vg.translate(0, heartFloat)
  vg.scale(heartPulse, heartPulse)

  local cgTex = getCrystalGlowTex()
  local cTx, cTy = vg.transformPoint(0, 0)
  local prevCSh = lg.getShader()
  if prevCSh then lg.setShader() end
  lg.setColor(1, 1, 1, vg.getAlpha())
  lg.draw(cgTex, cTx, cTy, 0, (36 * heartPulse) / 64, (36 * heartPulse) / 64, 32, 32)
  if prevCSh then lg.setShader(prevCSh) end
  lg.setColor(1, 1, 1, 1)

  vg.setFillColor("#ff1744")
  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(1.4)
  vg.beginPath()
  vg.moveTo(0, -12); vg.lineTo(8, -1); vg.lineTo(0, 12); vg.lineTo(-8, -1)
  vg.closePath()
  vg.fill()
  vg.stroke()

  -- Bright 3D upper-right facet
  vg.setFillColor(1, 1, 1, 0.45)
  vg.beginPath()
  vg.moveTo(0, -12); vg.lineTo(8, -1); vg.lineTo(0, 0)
  vg.closePath()
  vg.fill()
  vg.pop()

  -- 4. SPAWNED: Dashed 65px Interact Ring, Channeling Arc & Dynamic i18n Holographic Prompt Card
  if altar.state == "SPAWNED" then
    local interactR = altar.interactRadius or 65
    vg.setStrokeColor(1.0, 56 / 255, 56 / 255, 0.45)
    vg.setLineWidth(1.6)
    vg.setLineDash({ 7, 7 })
    vg.strokeCircle(0, 0, interactR, 40)
    vg.setLineDash(nil)

    local prog = altar.channelProgress or 0
    if prog > 0 then
      vg.setStrokeColor(1.0, 56 / 255, 56 / 255, 0.4)
      vg.setLineWidth(7)
      vg.strokeCircle(0, 0, 36, 32)
      vg.setStrokeColor("#ffd166")
      vg.setLineWidth(5)
      vg.setLineCap("round")
      vg.beginPath()
      vg.arc(0, 0, 36, -PI * 0.5, -PI * 0.5 + TAU * prog, false, 32)
      vg.stroke()
      vg.setLineCap("butt")
    end

    if player then
      local distToPlayer = sqrt((player.x - ax) ^ 2 + (player.y - ay) ^ 2)
      if distToPlayer <= interactR then
        local titleText = i18n.t("match.altar.title")
        local subText = i18n.t("match.altar.sub")
        local actionText = (prog > 0)
          and i18n.t("match.altar.channel", { percent = floor(prog * 100 + 0.5) })
          or i18n.t("match.altar.action")

        local titFont = theme.font("outfit", 22, 700) -- 11px bold @ 0.5x
        local subFont = theme.font("outfit", 18, 400) -- 9px @ 0.5x
        local actFont = theme.font("outfit", 19, 700) -- 9.5px bold @ 0.5x
        local titW = titFont:getWidth(titleText) * 0.5
        local subW = subFont:getWidth(subText) * 0.5
        local actW = actFont:getWidth(actionText) * 0.5
        local boxW = max(220, ceil(max(titW + 28, subW, actW) + 24))
        local boxH = 46
        local boxY = -92

        vg.setFillColor("rgba(14, 5, 8, 0.94)")
        vg.roundRect("fill", -boxW * 0.5, boxY, boxW, boxH, 6)
        vg.setStrokeColor("#ff3838")
        vg.setLineWidth(1.4)
        vg.roundRect("stroke", -boxW * 0.5, boxY, boxW, boxH, 6)

        -- Golden horizontal divider at boxY + 16
        vg.setStrokeColor(1.0, 209 / 255, 102 / 255, 0.4)
        vg.setLineWidth(1)
        vg.beginPath()
        vg.moveTo(-boxW * 0.5 + 10, boxY + 16)
        vg.lineTo(boxW * 0.5 - 10, boxY + 16)
        vg.stroke()

        -- Vector Bézier blood drop left of title
        local dropX = floor(-titW * 0.5 - 4 + 0.5)
        vg.setFillColor("#ff3838")
        vg.beginPath()
        vg.moveTo(dropX, boxY + 5)
        vg.bezierCurveTo(dropX - 3, boxY + 8, dropX - 3, boxY + 12, dropX, boxY + 12, 8)
        vg.bezierCurveTo(dropX + 3, boxY + 12, dropX + 3, boxY + 8, dropX, boxY + 5, 8)
        vg.closePath()
        vg.fill()

        -- Draw text using Love graphics at altar local origin
        local prevFont = lg.getFont()
        lg.push()
        lg.translate(ax, ay)
        lg.setFont(titFont)
        lg.setColor(1.0, 209 / 255, 102 / 255, baseAlpha)
        lg.print(titleText, 6 - titW * 0.5, boxY + 9 - titFont:getHeight() * 0.25, 0, 0.5, 0.5)

        lg.setFont(subFont)
        lg.setColor(221 / 255, 200 / 255, 200 / 255, baseAlpha) -- #ddc8c8
        lg.print(subText, -subW * 0.5, boxY + 24 - subFont:getHeight() * 0.25, 0, 0.5, 0.5)

        lg.setFont(actFont)
        if prog > 0 then
          lg.setColor(1.0, 118 / 255, 117 / 255, baseAlpha) -- #ff7675
        else
          lg.setColor(1, 1, 1, baseAlpha)
        end
        lg.print(actionText, -actW * 0.5, boxY + 37 - actFont:getHeight() * 0.25, 0, 0.5, 0.5)
        lg.pop()
        if prevFont then lg.setFont(prevFont) end
      end
    end
  end

  vg.pop()
  lg.setColor(1, 1, 1, 1)
end

-- Screen-space Active Ritual Top Countdown Bar (radar moved to unified pickupsRenderer.drawScreenRadar)
-- Blood Altar screen HUD is now rendered 1:1 directly inside src/ui/hud.lua (drawBloodAltarHud).
-- Kept exported as a no-op for backward compatibility with main.lua call sites.
function M.drawScreenHudAndRadar(_world, _cam, _fonts, _viewW, _viewH, _isMobile)
end

return M
