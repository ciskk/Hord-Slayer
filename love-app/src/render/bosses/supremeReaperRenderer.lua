-- love-app/src/render/bosses/supremeReaperRenderer.lua
-- 1:1 GPU vector port of Thanatos, Supreme Reaper (Boss 3):
--   render.js (3736L) body, SPAWN_INTRO, TriadClones, Lanterns, Trails
--   skinDetails.js (103L) drawReaperRegalia

local vg = require("src.render.vg")
local deathAnimation = require("src.render.deathAnimation")
local scythe = require("src.render.bosses.supremeReaperScythe")
local fx = require("src.render.bosses.supremeReaperEffects")

local M = {}

local BODY_SCALE = 1.20
local INTRO_DURATION = 360

local math_sin = math.sin
local math_cos = math.cos
local math_min = math.min
local math_max = math.max
local math_floor = math.floor
local PI = math.pi
local TAU = PI * 2

local function clamp01(v)
  if v < 0 then return 0 elseif v > 1 then return 1 end
  return v
end

-- Pre-compiled static gradients
local G = {
  shadow = vg.compileStops({
    { 0, "rgba(2, 5, 8, 0.75)" },
    { 0.65, "rgba(6, 14, 20, 0.30)" },
    { 1, "rgba(0, 0, 0, 0)" },
  }),
  introSeal1 = vg.compileStops({
    { 0, "rgba(0, 206, 201, 0.85)" },
    { 0.4, "rgba(6, 28, 38, 0.70)" },
    { 0.85, "rgba(2, 8, 14, 0.45)" },
    { 1, "rgba(0, 0, 0, 0)" },
  }),
  introSeal2 = vg.compileStops({
    { 0, "rgba(0, 206, 201, 0.95)" },
    { 0.45, "rgba(6, 28, 38, 0.85)" },
    { 0.9, "rgba(2, 8, 14, 0.5)" },
    { 1, "rgba(0, 0, 0, 0)" },
  }),
  introVignette = vg.compileStops({
    { 0, "rgba(2, 6, 12, 0.85)" },
    { 0.5, "rgba(4, 18, 26, 0.60)" },
    { 1, "rgba(0, 0, 0, 0)" },
  }),
  introColumn = vg.compileStops({
    { 0, "rgba(0, 0, 0, 0)" },
    { 0.3, "rgba(6, 28, 38, 0.75)" },
    { 0.5, "rgba(0, 206, 201, 0.9)" },
    { 0.7, "rgba(6, 28, 38, 0.75)" },
    { 1, "rgba(0, 0, 0, 0)" },
  }),
  coreVuln = vg.compileStops({
    { 0, "#95a5a6" }, { 0.6, "#34495e" }, { 1, "rgba(44, 62, 80, 0)" },
  }),
  coreP3 = vg.compileStops({
    { 0, "#ffffff" }, { 0.35, "#ff7675" }, { 0.75, "#ff4757" }, { 1, "rgba(142, 68, 173, 0)" },
  }),
  coreEnraged = vg.compileStops({
    { 0, "#ffffff" }, { 0.35, "#ff6b81" }, { 0.75, "#ff4757" }, { 1, "rgba(192, 57, 43, 0)" },
  }),
  coreNormal = vg.compileStops({
    { 0, "#ffffff" }, { 0.35, "#81ecec" }, { 0.75, "#00cec9" }, { 1, "rgba(0, 206, 201, 0)" },
  }),
  haloEnraged = vg.compileStops({
    { 0, "rgba(255, 71, 87, 0.65)" }, { 0.5, "rgba(255, 107, 129, 0.30)" }, { 1, "rgba(0, 0, 0, 0)" },
  }),
  haloNormal = vg.compileStops({
    { 0, "rgba(0, 206, 201, 0.55)" }, { 0.5, "rgba(129, 236, 236, 0.25)" }, { 1, "rgba(0, 0, 0, 0)" },
  }),
  eyeNormal = vg.compileStops({
    { 0, "#ffffff" }, { 0.5, "#81ecec" }, { 1, "rgba(0, 206, 201, 0)" },
  }),
  eyeEnraged = vg.compileStops({
    { 0, "#ffffff" }, { 0.5, "#ff6b81" }, { 1, "rgba(255, 71, 87, 0)" },
  }),
  eyeVuln = vg.compileStops({
    { 0, "#ffffff" }, { 0.5, "#7f8c8d" }, { 1, "rgba(99, 110, 114, 0)" },
  }),
  mouthNormal = vg.compileStops({
    { 0, "#ffffff" }, { 0.5, "#81ecec" }, { 1, "#00cec9" },
  }),
  mouthEnraged = vg.compileStops({
    { 0, "#ffffff" }, { 0.5, "#ff6b81" }, { 1, "#ff4757" },
  }),
  mouthP3 = vg.compileStops({
    { 0, "#ffffff" }, { 0.5, "#ffffff" }, { 1, "#ff7675" },
  }),
  mouthVuln = vg.compileStops({
    { 0, "#ffffff" }, { 0.5, "#7f8c8d" }, { 1, "#636e72" },
  }),
  regaliaPlate = vg.compileStops({
    { 0, "#394350" }, { 0.5, "#111d28" }, { 1, "#26343e" },
  }),
  lanternNormal = vg.compileStops({
    { 0, "#ffffff" }, { 0.4, "#81ecec" }, { 1, "#00cec9" },
  }),
  lanternEnraged = vg.compileStops({
    { 0, "#ffffff" }, { 0.4, "#ff6b81" }, { 1, "#c0392b" },
  }),
}

local descRad = vg.radialGradientCompiled(0, 0, 0, 0, 0, 1, G.shadow)
local descLin = vg.linearGradientCompiled(0, 0, 1, 0, G.regaliaPlate)
local dynAuraRad = vg.radialGradient(0, -20, 15, 0, -20, 130, {
  { 0, "rgba(255, 255, 255, 0.3)" },
  { 0.6, "rgba(255, 255, 255, 0.1)" },
  { 1, "rgba(255, 255, 255, 0)" },
})
dynAuraRad.stopsId = nil

local function useRad(x0, y0, r0, x1, y1, r1, c)
  descRad.x0, descRad.y0, descRad.r0 = x0, y0, math_max(0, r0 or 0)
  descRad.x1, descRad.y1, descRad.r1 = x1, y1, math_max(0.001, r1 or 0.001)
  descRad.stopCount, descRad.stops, descRad.colors, descRad.stopsId = c.stopCount, c.stops, c.colors, c.stopsId
  vg.setFillGradient(descRad)
end

local function useLin(x0, y0, x1, y1, c)
  descLin.x0, descLin.y0, descLin.x1, descLin.y1 = x0, y0, x1, y1
  descLin.stopCount, descLin.stops, descLin.colors, descLin.stopsId = c.stopCount, c.stops, c.colors, c.stopsId
  vg.setFillGradient(descLin)
end

local D_4_4 = { 4, 4 }
local D_5_5 = { 5, 5 }
local CRACK_ANGLES = { 0.15, 0.78, 1.45, 2.25, 3.05, 3.85, 4.65, 5.55 }
local FEATHER_TIERS = {
  { rx = 1.04, ry = -0.08, w = 0.82, h = -0.22 },
  { rx = 0.92, ry = 0.08, w = 0.72, h = -0.12 },
  { rx = 0.82, ry = 0.22, w = 0.60, h = -0.04 },
  { rx = 0.68, ry = 0.30, w = 0.48, h = 0.04 },
  { rx = 0.52, ry = 0.35, w = 0.32, h = 0.12 },
}
local BONE_NODES = { 0.25, 0.55, 0.85 }
local SHOULDER_RIVETS = { { 18, -29 }, { 31, -24 }, { 28, -16 } }
local INTRO_FAKE_BOSS = { scytheAngle = 0, scytheGlow = 1.0, crankAngle = 0 }
local CLONE_BOSS = { scytheAngle = 0.2, scytheGlow = 1.0, crankAngle = 0 }

-- =========================================================================
-- BODY COMPONENTS (render.js:581-1518)
-- =========================================================================
local function drawReaperShadow(e, bob, isVuln, collapseProg)
  collapseProg = collapseProg or 0
  local shadowY = 56 + (isVuln and 12 or 0) + collapseProg * 6
  local shadowR = math_max(8, (e.radius or 48) * 0.90 - (isVuln and 0 or bob * 0.35) + collapseProg * 14)
  useRad(0, shadowY, 4, 0, shadowY, shadowR, G.shadow)
  vg.fillEllipse(0, shadowY, shadowR, shadowR * (0.35 + collapseProg * 0.1), 0, 28)
  vg.setFillGradient(nil)
end

local function drawGhostTrail(e)
  local list = e.ghostTrail
  if not list or #list == 0 then return end
  local rad = e.radius or 48
  for i = 1, #list do
    local t = list[i]
    if (t.alpha or 0) > 0 then
      vg.push()
      vg.mulAlpha(t.alpha)
      vg.setFillColor(t.enraged and "rgba(255, 71, 87, 0.35)" or "rgba(0, 206, 201, 0.28)")
      vg.fillEllipse(t.x - e.x, t.y - e.y, rad * 0.75 * BODY_SCALE, rad * 0.95 * BODY_SCALE, 0, 20)
      vg.pop()
    end
  end
end

local function drawAfterImages(e)
  local list = e.afterImages
  if not list or #list == 0 then return end
  local rad = e.radius or 48
  for i = 1, #list do
    local ai = list[i]
    local a = ((ai.life or 0) / math_max(1, ai.maxLife or 1)) * (ai.alpha or 0.6)
    if a > 0 then
      vg.push()
      vg.translate(ai.x - e.x, ai.y - e.y)
      vg.scale((ai.facing or 1) * BODY_SCALE, BODY_SCALE)
      vg.mulAlpha(a)
      vg.setFillColor("rgba(0, 206, 201, 0.35)")
      vg.fillEllipse(0, -10, rad * 0.8, rad * 1.1, 0, 20)
      vg.setStrokeColor("#81ecec"); vg.setLineWidth(3)
      vg.beginPath(); vg.arc(28, -25, 45, -0.2, PI * 0.7, false, 18); vg.stroke()
      vg.pop()
    end
  end
end

local function drawEyeTrails(e)
  local list = e.eyeTrails
  if not list or #list < 2 then return end
  for i = 1, #list do
    local pt = list[i]
    local ratio = (pt.life or 0) / math_max(1, pt.maxLife or 1)
    local alpha = ratio * 0.75
    local size = math_max(1, ratio * 4)
    vg.setFillColor(pt.isEnraged and { 1, 71 / 255, 87 / 255, alpha } or { 0, 206 / 255, 201 / 255, alpha })
    local ox, oy = pt.x - e.x, pt.y - e.y
    local sep = 5 * (pt.facing or 1) * BODY_SCALE
    vg.fillCircle(ox - sep, oy, size, 8)
    vg.fillCircle(ox + sep, oy, size, 8)
  end
end

local function drawSpectralWings(e, bob, isVuln, isEnraged, flap, customSpan)
  local baseSpan = (customSpan ~= nil) and customSpan or (e.wingSpan or 0.60)
  local isP3 = e.isPhase3 or false
  local boneCol = isVuln and "#636e72" or (isP3 and "#ff7675" or (isEnraged and "#ff6b81" or "#81ecec"))
  local boneShade = isVuln and "#2d3436" or (isP3 and "#3a070e" or (isEnraged and "#5a0d14" or "#0f323d"))
  local ectoFill = isVuln and "rgba(45, 52, 54, 0.35)" or (isP3 and "rgba(255, 71, 87, 0.38)" or (isEnraged and "rgba(255, 71, 87, 0.28)" or "rgba(0, 206, 201, 0.25)"))
  local ectoGlow = isVuln and "rgba(99, 110, 114, 0.2)" or (isP3 and "rgba(255, 118, 117, 0.55)" or (isEnraged and "rgba(255, 107, 129, 0.4)" or "rgba(129, 236, 236, 0.4)"))
  local fTipCol = (not isP3 and isEnraged) and "#ff6b81" or "#ffffff"

  local pairsDef = {
    { kind = "JUDGEMENT", spanScale = isP3 and 1.45 or (isEnraged and 1.25 or 1.05), ang = -0.34 + flap, oy = -10, len = 112 },
    { kind = "BONE_RUNES", spanScale = isP3 and 1.15 or (isEnraged and 1.00 or 0.85), ang = 0.06 + flap * 0.7, oy = 6, len = 90 },
    { kind = "VOID_MIST", spanScale = isP3 and 0.95 or (isEnraged and 0.80 or 0.65), ang = 0.44 - flap * 0.4, oy = 22, len = 75 },
  }

  vg.push()
  vg.translate(0, -18 + bob)
  for side = -1, 1, 2 do
    vg.push()
    vg.scale(side, 1)
    for pi = 1, 3 do
      local pr = pairsDef[pi]
      vg.push()
      vg.translate(10, pr.oy)
      vg.rotate(isVuln and 0.68 or (pr.ang * baseSpan))
      local wLen = pr.len * baseSpan * pr.spanScale

      if pr.kind == "JUDGEMENT" then
        vg.setFillColor(ectoFill)
        vg.beginPath()
        vg.moveTo(0, 0)
        vg.quadraticCurveTo(wLen * 0.45, -wLen * 0.36, wLen * 0.92, -wLen * 0.24)
        vg.lineTo(wLen * 1.04, -wLen * 0.08)
        vg.lineTo(wLen * 0.84, wLen * 0.22)
        vg.lineTo(wLen * 0.54, wLen * 0.34)
        vg.lineTo(wLen * 0.25, wLen * 0.24)
        vg.closePath(); vg.fill()

        vg.setLineWidth(1.8)
        for fi = 1, #FEATHER_TIERS do
          local ft = FEATHER_TIERS[fi]
          local fx2, fy2 = wLen * ft.rx, wLen * ft.ry
          local rx, ry = wLen * ft.w, wLen * ft.h
          vg.setStrokeColor(ectoGlow)
          vg.beginPath()
          vg.moveTo(rx, ry); vg.lineTo(fx2, fy2); vg.lineTo(rx - 6, ry + 10)
          vg.stroke()
          vg.setFillColor(fTipCol)
          vg.fillRect(fx2 - 1.5, fy2 - 1.5, 3, 3)
        end

        vg.setLineCap("round")
        vg.setStrokeColor(boneShade); vg.setLineWidth(4.6)
        vg.beginPath(); vg.moveTo(0, 0); vg.quadraticCurveTo(wLen * 0.42, -wLen * 0.38, wLen * 0.94, -wLen * 0.22); vg.stroke()
        vg.setStrokeColor(boneCol); vg.setLineWidth(2.4); vg.stroke()

        vg.setFillColor(boneCol)
        vg.beginPath()
        vg.moveTo(wLen * 0.42, -wLen * 0.38); vg.lineTo(wLen * 0.50, -wLen * 0.52); vg.lineTo(wLen * 0.36, -wLen * 0.32)
        vg.closePath(); vg.fill()
      elseif pr.kind == "BONE_RUNES" then
        vg.setFillColor(ectoFill)
        vg.beginPath()
        vg.moveTo(0, 0)
        vg.quadraticCurveTo(wLen * 0.45, -wLen * 0.22, wLen * 0.88, -wLen * 0.12)
        vg.lineTo(wLen * 0.98, 0.05)
        vg.lineTo(wLen * 0.72, wLen * 0.25)
        vg.lineTo(wLen * 0.35, wLen * 0.28)
        vg.closePath(); vg.fill()

        vg.setStrokeColor(boneShade); vg.setLineWidth(3.6)
        vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(wLen * 0.45, -wLen * 0.14); vg.lineTo(wLen * 0.90, -wLen * 0.08); vg.stroke()
        vg.setStrokeColor(boneCol); vg.setLineWidth(1.8); vg.stroke()

        for ni = 1, #BONE_NODES do
          local n = BONE_NODES[ni]
          local nx, ny = wLen * n, -wLen * (n * 0.12)
          vg.setFillColor(boneShade); vg.fillCircle(nx, ny, 3.2, 10)
          vg.setFillColor(boneCol); vg.fillCircle(nx, ny, 1.8, 8)
        end

        vg.setStrokeColor(ectoGlow); vg.setLineWidth(1.4)
        vg.beginPath()
        vg.moveTo(wLen * 0.45, -wLen * 0.14); vg.lineTo(wLen * 0.72, wLen * 0.25)
        vg.moveTo(wLen * 0.65, -wLen * 0.10); vg.lineTo(wLen * 0.98, 0.05)
        vg.stroke()
      else
        local st = (e.clothWavePhase or 0) * 2
        local w1 = math_sin(st + pr.oy) * 6
        local w2 = math_cos(st * 1.4) * 5
        vg.setFillColor(ectoFill); vg.setStrokeColor(ectoGlow); vg.setLineWidth(1.2)
        vg.beginPath()
        vg.moveTo(0, 0)
        vg.quadraticCurveTo(wLen * 0.35 + w1, wLen * 0.15, wLen * 0.70 + w2, wLen * 0.38)
        vg.quadraticCurveTo(wLen * 0.45, wLen * 0.50, 0, wLen * 0.30)
        vg.closePath(); vg.fill(); vg.stroke()

        vg.setStrokeColor(boneCol); vg.setLineWidth(1.0)
        vg.beginPath(); vg.moveTo(0, 0); vg.quadraticCurveTo(wLen * 0.30, wLen * 0.20, wLen * 0.65 + w2, wLen * 0.36); vg.stroke()
      end
      vg.pop()
    end
    vg.pop()
  end
  vg.pop()
end

local function drawEclipseHalo(e, bob, fc, isVuln, isEnraged, isPhase3, collapseProg)
  local haloY = -64 + bob + (collapseProg or 0) * 10
  local haloR = 26
  local hAngle = e.haloAngle or (fc * 0.02)

  vg.push()
  vg.translate(0, haloY)
  vg.scale(1, 0.44)
  if e.phaseCinematic then
    local morph = e.phaseCinematic.morphProgress or 0
    local hs = 0.35 + 0.65 * morph
    vg.scale(hs, hs)
    vg.mulAlpha(math_min(1, morph * 1.3))
  end

  if isPhase3 then
    for s = 0, 3 do
      vg.push()
      vg.rotate(hAngle * 2.2 + s * (PI * 0.5))
      vg.setStrokeColor("#ff7675"); vg.setLineWidth(3.2)
      vg.beginPath(); vg.arc(0, 0, haloR * 1.15, -0.3, 0.3, false, 12); vg.stroke()
      vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.6); vg.stroke()
      vg.setFillColor("#ffffff")
      vg.fillRect(math_cos(0.3) * haloR * 1.15 - 2, math_sin(0.3) * haloR * 1.15 - 2, 4, 4)
      vg.pop()
    end
  else
    useRad(0, 0, haloR * 0.7, 0, 0, haloR * 1.5, isEnraged and G.haloEnraged or G.haloNormal)
    vg.fillCircle(0, 0, haloR * 1.5, 28)
    vg.setFillGradient(nil)

    vg.setStrokeColor(isEnraged and "#ff4757" or "#f39c12"); vg.setLineWidth(2.4)
    vg.strokeCircle(0, 0, haloR, 28)
    vg.setStrokeColor(isEnraged and "#ff6b81" or "#ffeaa7"); vg.setLineWidth(1.0)
    vg.strokeCircle(0, 0, haloR - 3.5, 24)

    vg.setFillColor(isEnraged and "#ffffff" or "#00cec9")
    for g = 0, 7 do
      local ga = hAngle + g * (TAU / 8)
      vg.fillRect(math_cos(ga) * haloR - 1.5, math_sin(ga) * haloR - 1.5, 3, 3)
    end

    vg.setFillColor("#020509")
    vg.fillCircle(0, 0, haloR * 0.65, 22)

    vg.setStrokeColor(isEnraged and "rgba(255, 107, 129, 0.85)" or "rgba(241, 196, 15, 0.85)")
    vg.setLineWidth(1.6)
    vg.beginPath()
    vg.moveTo(0, -haloR * 1.35); vg.lineTo(0, haloR * 1.35)
    vg.moveTo(-haloR * 1.35, 0); vg.lineTo(haloR * 1.35, 0)
    vg.stroke()
  end
  vg.pop()
end

local function drawDorsalSpineAndBackRibs(bob, isVuln, isEnraged, collapseProg)
  local c8 = (collapseProg or 0) * 8
  vg.setStrokeColor(isVuln and "#2d3436" or (isEnraged and "#3a070e" or "#0c1921"))
  vg.setLineWidth(3.4); vg.setLineCap("round")
  vg.beginPath(); vg.moveTo(0, -22 + bob + c8); vg.lineTo(0, 8 + bob + c8); vg.stroke()
  for r = 0, 3 do
    vg.beginPath()
    vg.arc(0, -18 + r * 6.5 + bob + c8, 16 - r * 2.2, PI * 0.15, PI * 0.85, false, 14)
    vg.stroke()
  end
end

local function drawReaperRobe(e, bob, fc, isVuln, isEnraged, tilt, collapseProg)
  local t = fc * 0.07
  tilt = tilt or 0
  collapseProg = collapseProg or 0
  local drape1 = (math_sin(t) * 9 + math_cos(t * 1.8) * 4) + (tilt * 18)
  local drape2 = (math_cos(t * 1.2) * 8 + math_sin(t * 2.3) * 3) + (tilt * 18)
  local drapeMid = math_sin(t * 1.5 + 1.2) * 6

  local isP3 = e.isPhase3 or false
  local voidBlack = isVuln and "#13191d" or (isP3 and "#020005" or (isEnraged and "#180306" or "#020509"))
  local robeDeep = isVuln and "#1e272e" or (isP3 and "#1a040b" or (isEnraged and "#2c080d" or "#061019"))
  local robeInner = isVuln and "#2c3e50" or (isP3 and "#330814" or (isEnraged and "#4a0e16" or "#0a1e2a"))
  local soulCyan = isVuln and "#636e72" or (isP3 and "#ff7675" or (isEnraged and "#ff4757" or "#00cec9"))
  local goldTrim = isEnraged and "#ff7675" or "#f39c12"
  local spread = collapseProg * 16
  local yOff = collapseProg * 12

  -- Layer 1: Undercloak
  vg.setFillColor(robeInner)
  vg.beginPath()
  vg.moveTo(0, -58 + bob)
  vg.quadraticCurveTo(-54 - spread, -10 + bob, -44 - spread + drape1, 52 + bob + yOff)
  vg.quadraticCurveTo(0, 38 + bob, 44 + spread + drape2, 52 + bob + yOff)
  vg.quadraticCurveTo(54 + spread, -10 + bob, 0, -58 + bob)
  vg.closePath(); vg.fill()

  if not isVuln then
    local wp = e.clothWavePhase or 0
    vg.setStrokeColor(isEnraged and "rgba(255, 107, 129, 0.22)" or "rgba(129, 236, 236, 0.20)")
    vg.setLineWidth(1.4)
    for w = 0, 2 do
      local prog = (wp + w * 0.33) % 1
      vg.beginPath()
      vg.arc(math_sin(prog * TAU) * (20 + spread * 0.5), -20 + prog * 65 + bob + yOff * 0.5, 4.5 * (1 - prog * 0.3), 0, PI, false, 10)
      vg.stroke()
    end
  end

  -- Layer 2: Outer void shroud
  vg.setFillColor(voidBlack)
  vg.beginPath()
  vg.moveTo(0, -54 + bob)
  vg.quadraticCurveTo(-50 - spread, -12 + bob, -38 - spread + drape1 * 0.8, 48 + bob + yOff)
  vg.lineTo(-20 + drapeMid, 45 + bob + yOff)
  vg.lineTo(-6, 50 + bob + yOff)
  vg.lineTo(6, 47 + bob + yOff)
  vg.lineTo(20 + drapeMid, 46 + bob + yOff)
  vg.lineTo(38 + spread + drape2 * 0.8, 48 + bob + yOff)
  vg.quadraticCurveTo(50 + spread, -12 + bob, 0, -54 + bob)
  vg.closePath(); vg.fill()

  -- Layer 3: Gothic sleeves
  vg.setFillColor(robeDeep)
  vg.beginPath()
  vg.moveTo(-18, -26 + bob); vg.quadraticCurveTo(-34, -10 + bob, -38 + drape1 * 0.4, 20 + bob + yOff * 0.6)
  vg.lineTo(-26 + drape1 * 0.3, 24 + bob + yOff * 0.6); vg.quadraticCurveTo(-22, -6 + bob, -14, -20 + bob)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(18, -26 + bob); vg.quadraticCurveTo(34, -10 + bob, 38 + drape2 * 0.4, 20 + bob + yOff * 0.6)
  vg.lineTo(26 + drape2 * 0.3, 24 + bob + yOff * 0.6); vg.quadraticCurveTo(22, -6 + bob, 14, -20 + bob)
  vg.closePath(); vg.fill()

  -- Layer 4: Central stole & gold judgment sashes
  vg.beginPath()
  vg.moveTo(0, -42 + bob)
  vg.quadraticCurveTo(-26, bob, -16 + drapeMid, 44 + bob + yOff)
  vg.lineTo(16 + drapeMid, 44 + bob + yOff)
  vg.quadraticCurveTo(26, bob, 0, -42 + bob)
  vg.closePath(); vg.fill()

  for s = -1, 1, 2 do
    local sx = s * 8 + drapeMid * 0.5
    vg.setStrokeColor(goldTrim); vg.setLineWidth(1.2)
    vg.beginPath(); vg.moveTo(s * 7, -36 + bob); vg.lineTo(sx, 42 + bob + yOff); vg.stroke()
    vg.setFillColor(goldTrim)
    for r = 0, 3 do
      vg.fillRect(sx - 1.5, -24 + r * 16 + bob + yOff * 0.6 - 1.5, 3, 3)
    end
  end

  -- Layer 5: Luminous hem border
  vg.setStrokeColor(soulCyan); vg.setLineWidth(2.4)
  vg.beginPath()
  vg.moveTo(-38 - spread + drape1 * 0.8, 48 + bob + yOff)
  vg.quadraticCurveTo(-18 + drapeMid, 42 + bob + yOff, 0, 46 + bob + yOff)
  vg.quadraticCurveTo(18 + drapeMid, 42 + bob + yOff, 38 + spread + drape2 * 0.8, 48 + bob + yOff)
  vg.stroke()

  -- Deterministic rising embers
  if not isVuln and math_floor(fc) % 3 == 0 then
    local sx = math_sin(fc * 2.37) * (35 + spread * 0.5)
    local sy = 46 + bob + yOff + (math_cos(fc * 1.91) * 0.5 + 0.5) * 6
    vg.push()
    vg.mulAlpha(0.50)
    vg.setFillColor(((math_floor(fc) % 6) == 0) and (isP3 and "#ffffff" or (isEnraged and "#ff6b81" or "#81ecec")) or soulCyan)
    vg.fillRect(sx, sy, 2.5, 2.5)
    vg.pop()
  end
end

local function drawSoulNexusCore(bob, fc, isVuln, isEnraged, collapseProg, isPhase3)
  local coreY = -12 + bob + (collapseProg or 0) * 8
  local coreR = math_max(6, 16 + math_sin(fc * (isPhase3 and 0.32 or (isEnraged and 0.24 or 0.14))) * 3.5)
  local g = isVuln and G.coreVuln or (isPhase3 and G.coreP3 or (isEnraged and G.coreEnraged or G.coreNormal))
  useRad(0, coreY, 2, 0, coreY, coreR, g)
  vg.fillCircle(0, coreY, coreR, 24)
  vg.setFillGradient(nil)

  if not isVuln then
    vg.setFillColor("#ffffff")
    local pDist = coreR * 0.72
    for p = 0, 2 do
      local pAng = fc * 0.08 + p * (TAU / 3)
      vg.fillRect(math_cos(pAng) * pDist - 1.5, coreY + math_sin(pAng) * (pDist * 0.5) - 1.5, 3, 3)
    end
  end
end

local function drawFrontRibcageArmor(bob, isVuln, isEnraged, collapseProg)
  local c8 = (collapseProg or 0) * 8
  local boneCol = isVuln and "#576574" or (isEnraged and "#f8d7da" or "#e6f2f2")
  local boneBevel = isVuln and "#7f8c8d" or "#ffffff"
  vg.setLineCap("round")
  for r = 0, 3 do
    local ry = -20 + r * 6.5 + bob + c8
    local rw = 18 - r * 2.5
    vg.setStrokeColor(boneBevel); vg.setLineWidth(1.0)
    vg.beginPath(); vg.arc(0, ry - 0.6, rw, PI * 0.12, PI * 0.88, false, 14); vg.stroke()
    vg.setStrokeColor(boneCol); vg.setLineWidth(2.6)
    vg.beginPath(); vg.arc(0, ry, rw, PI * 0.12, PI * 0.88, false, 14); vg.stroke()
  end
  vg.setStrokeColor(boneCol); vg.setLineWidth(2.0)
  vg.beginPath(); vg.moveTo(0, -22 + bob + c8); vg.lineTo(0, bob + c8); vg.stroke()
end

local function drawReaperArmsAndGauntlets(bob, isEnraged, collapseProg)
  collapseProg = collapseProg or 0
  local metalPlates = "#222d36"
  local trimColor = isEnraged and "#ff4757" or "#00cec9"
  local boneWhite = isEnraged and "#f1dcd6" or "#e6f2f2"

  -- Right arm gripping scythe
  local rsx, rsy = 16, -24 + bob + collapseProg * 10
  local rhx, rhy = 36, -18 + bob + collapseProg * 14
  vg.setLineCap("round")
  vg.setStrokeColor("#061019"); vg.setLineWidth(7.0)
  vg.beginPath(); vg.moveTo(rsx, rsy); vg.lineTo(rsx + 12, rsy + 8); vg.lineTo(rhx - 4, rhy); vg.stroke()

  vg.setFillColor(metalPlates); vg.fillRect(rhx - 7, rhy - 5, 8, 10)
  vg.setStrokeColor(trimColor); vg.setLineWidth(1.2); vg.strokeRect(rhx - 7, rhy - 5, 8, 10)
  vg.setFillColor(boneWhite)
  for f = 0, 2 do
    vg.fillCircle(rhx - 2, rhy - 3 + f * 3, 1.8, 8)
  end

  -- Left arm
  local lsx, lsy = -16, -22 + bob + collapseProg * 10
  local lhx, lhy = 8, 12 + bob + collapseProg * 12
  vg.setStrokeColor("#061019"); vg.setLineWidth(6.5)
  vg.beginPath(); vg.moveTo(lsx, lsy); vg.quadraticCurveTo(lsx + 4, lsy + 22, lhx, lhy); vg.stroke()

  vg.setFillColor(metalPlates); vg.fillCircle(lhx, lhy, 4.5, 14)
  vg.setStrokeColor(trimColor); vg.setLineWidth(1.2); vg.strokeCircle(lhx, lhy, 4.5, 14)
  vg.setStrokeColor(boneWhite); vg.setLineWidth(1.6)
  vg.beginPath()
  for f = 0, 2 do
    local fa = -0.4 + f * 0.4
    vg.moveTo(lhx, lhy); vg.lineTo(lhx + math_cos(fa) * 7, lhy + math_sin(fa) * 7)
  end
  vg.stroke()
end

local function drawMaskAndEyes(e, bob, fc, isVuln, isEnraged, collapseProg)
  local headY = -36 + bob + (collapseProg or 0) * 10
  local jawDrop = e.jawDrop or 0
  local isP3 = e.isPhase3 or false

  local soulCyan = isVuln and "#636e72" or (isP3 and "#ff7675" or (isEnraged and "#ff4757" or "#00cec9"))
  local boneWhite = isVuln and "#636e72" or (isP3 and "#f5e6e8" or (isEnraged and "#f1dcd6" or "#e6f2f2"))
  local boneShade = isVuln and "#2d3436" or (isP3 and "#4a0e16" or (isEnraged and "#4a151b" or "#1e3842"))

  -- 1. Abyssal hood
  vg.setFillColor("#020509")
  vg.setStrokeColor(isEnraged and "#5a0d14" or "#0a232f")
  vg.setLineWidth(2.0)
  vg.beginPath()
  vg.moveTo(0, headY - 28); vg.lineTo(19, headY - 16); vg.lineTo(21, headY + 14)
  vg.lineTo(0, headY + 24); vg.lineTo(-21, headY + 14); vg.lineTo(-19, headY - 16); vg.closePath()
  vg.fill(); vg.stroke()

  -- 2. Ram horns with etched glowing runes
  vg.setLineCap("round")
  local runePulse = (math_sin(fc * 0.15) + 1) * 0.5
  for side = -1, 1, 2 do
    vg.push()
    vg.scale(side, 1)
    vg.setStrokeColor(boneShade); vg.setLineWidth(3.6)
    vg.beginPath(); vg.moveTo(10, headY - 15); vg.bezierCurveTo(26, headY - 34, 38, headY - 26, 32, headY - 8); vg.stroke()
    vg.setStrokeColor(isP3 and "#ff7675" or (isEnraged and "#ff6b81" or "#81ecec")); vg.setLineWidth(1.8); vg.stroke()

    vg.setStrokeColor(boneShade); vg.setLineWidth(2.2)
    vg.beginPath()
    vg.moveTo(18, headY - 24); vg.lineTo(24, headY - 20)
    vg.moveTo(27, headY - 26); vg.lineTo(32, headY - 20)
    vg.stroke()

    vg.push()
    vg.mulAlpha(0.5 + runePulse * 0.5)
    vg.setFillColor(isP3 and "#ffffff" or soulCyan)
    vg.fillRect(21, headY - 22, 2.5, 2.5)
    vg.fillRect(29, headY - 24, 2.5, 2.5)
    vg.pop()
    vg.pop()
  end

  -- 3. 3D faceted skull mask
  vg.setFillColor(boneWhite)
  vg.beginPath()
  vg.moveTo(0, headY - 16); vg.lineTo(13, headY - 6); vg.lineTo(11, headY + 5); vg.lineTo(6, headY + 11)
  vg.lineTo(0, headY + 13); vg.lineTo(-6, headY + 11); vg.lineTo(-11, headY + 5); vg.lineTo(-13, headY - 6)
  vg.closePath(); vg.fill()

  vg.setFillColor(boneShade)
  vg.beginPath()
  vg.moveTo(7, headY - 6); vg.lineTo(13, headY - 6); vg.lineTo(11, headY + 5); vg.lineTo(7, headY + 3)
  vg.closePath(); vg.fill()

  vg.setFillColor("#020509")
  vg.beginPath(); vg.moveTo(0, headY + 2); vg.lineTo(-2.5, headY + 7); vg.lineTo(2.5, headY + 7); vg.closePath(); vg.fill()

  vg.setFillColor(boneWhite)
  for t = -3, 3, 2 do
    vg.fillRect(t - 0.7, headY + 11, 1.4, 2.5)
  end

  -- 4. Articulated jaw with oral flame
  vg.push()
  vg.translate(0, headY + 13 + jawDrop * 7)
  vg.rotate(jawDrop * 0.12)
  if jawDrop > 0.08 then
    local mg = isVuln and G.mouthVuln or (isP3 and G.mouthP3 or (isEnraged and G.mouthEnraged or G.mouthNormal))
    useRad(0, 0, 1, 0, 0, 8, mg)
    vg.fillEllipse(0, -2, 5, math_max(0.5, jawDrop * 4), 0, 14)
    vg.setFillGradient(nil)
    if math_floor(fc) % 2 == 0 then
      vg.push()
      vg.mulAlpha(0.6)
      vg.setFillColor(isVuln and "#7f8c8d" or (isP3 and "#ffffff" or (isEnraged and "#ff6b81" or "#81ecec")))
      vg.fillRect(math_sin(fc * 3.1) * 2, -4 - ((fc * 0.7) % 8), 2, 2)
      vg.pop()
    end
  end
  vg.setFillColor(boneWhite)
  vg.beginPath(); vg.moveTo(-4, 0); vg.lineTo(4, 0); vg.lineTo(2.5, 6); vg.lineTo(-2.5, 6); vg.closePath(); vg.fill()
  vg.setFillColor(boneShade); vg.fillRect(-2, 1, 4, 4)
  vg.setFillColor(boneWhite)
  for t = -2, 2, 2 do
    vg.fillRect(t - 0.6, -1.8, 1.2, 2.0)
  end
  vg.pop()

  -- 5. Eye sockets & eyes (Black-hole accretion rings in P3!)
  vg.setFillColor("#020406")
  vg.fillEllipse(-5.5, headY - 1, 4.5, 3.2, -0.15, 14)
  vg.fillEllipse(5.5, headY - 1, 4.5, 3.2, 0.15, 14)

  local eyeR = 3.6 + (e.eyePulse or 0.5) * 1.8
  if isP3 then
    for sx = -5.5, 5.5, 11 do
      vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.8)
      vg.strokeCircle(sx, headY - 1, eyeR * 1.1, 16)
      vg.setStrokeColor("#ff7675"); vg.setLineWidth(2.4)
      vg.beginPath(); vg.arc(sx, headY - 1, eyeR * 1.3, fc * 0.1, fc * 0.1 + PI * 1.3, false, 16); vg.stroke()
      vg.setFillColor("#000000")
      vg.fillCircle(sx, headY - 1, eyeR * 0.6, 12)
    end
  else
    local eg = isVuln and G.eyeVuln or (isEnraged and G.eyeEnraged or G.eyeNormal)
    for sx = -5.5, 5.5, 11 do
      useRad(sx, headY - 1, 1, sx, headY - 1, eyeR, eg)
      vg.fillCircle(sx, headY - 1, eyeR, 14)
    end
    vg.setFillGradient(nil)
  end
end

-- =========================================================================
-- REGALIA (skinDetails.js - 103L)
-- =========================================================================
local function drawReaperRegalia(bob, fc, isVuln, isEnraged, isPhase3, collapse)
  local time = fc * 0.035
  local metal = isVuln and "#657577" or (isPhase3 and "#e4d4ef" or (isEnraged and "#d79586" or "#d7bd77"))
  local light = isVuln and "#788889" or (isPhase3 and "#fff1ff" or (isEnraged and "#ff637c" or "#81ecec"))

  vg.push()
  vg.translate(0, bob + (collapse or 0) * 10)
  vg.mulAlpha(isVuln and 0.45 or 0.88)
  vg.setLineJoin("round")

  -- Layered shoulder reliquaries + rivets + hanging chain + hourglass
  for side = -1, 1, 2 do
    vg.push()
    vg.scale(side, 1)
    useLin(15, -32, 34, -13, G.regaliaPlate)
    vg.setStrokeColor(metal); vg.setLineWidth(0.9)
    vg.beginPath()
    vg.moveTo(14, -30); vg.lineTo(24, -35); vg.lineTo(36, -24); vg.lineTo(30, -13); vg.lineTo(18, -18)
    vg.closePath(); vg.fill(); vg.setFillGradient(nil); vg.stroke()

    vg.beginPath()
    vg.moveTo(19, -28); vg.lineTo(24, -31); vg.lineTo(31, -24); vg.lineTo(27, -19); vg.lineTo(21, -21)
    vg.closePath(); vg.stroke()

    vg.setFillColor(metal)
    for ri = 1, #SHOULDER_RIVETS do
      vg.fillCircle(SHOULDER_RIVETS[ri][1], SHOULDER_RIVETS[ri][2], 1.2, 8)
    end
    vg.setFillColor(light)
    vg.beginPath(); vg.moveTo(24, -28); vg.lineTo(27, -24); vg.lineTo(24, -20); vg.lineTo(22, -24); vg.closePath(); vg.fill()

    vg.setStrokeColor(metal); vg.setLineWidth(0.75)
    local sway = math_sin(time + side) * 2
    for i = 0, 5 do
      vg.strokeEllipse(30 + sway * i / 6, -12 + i * 4, 1.5, 2.6, -0.15, 10)
    end
    vg.translate(30 + sway, 15)
    vg.beginPath(); vg.moveTo(-3, -4); vg.lineTo(3, -4); vg.lineTo(-3, 4); vg.lineTo(3, 4); vg.closePath(); vg.stroke()
    vg.pop()
  end

  -- Embroidered robe panels & hood etchings
  for side = -1, 1, 2 do
    vg.push()
    vg.scale(side, 1)
    vg.setStrokeColor(metal); vg.setLineWidth(0.65)
    vg.beginPath(); vg.moveTo(13, -7); vg.quadraticCurveTo(19, 17, 22, 39); vg.stroke()
    for i = 0, 4 do
      local y = 2 + i * 7
      local x = 15 + i * 1.3 + math_sin(time + i * 0.4) * 0.7
      vg.setStrokeColor(metal)
      vg.beginPath(); vg.moveTo(x, y - 2); vg.lineTo(x + 2.7, y); vg.lineTo(x, y + 2); vg.lineTo(x - 2.7, y); vg.closePath(); vg.stroke()
      vg.setFillColor(light); vg.fillRect(x - 0.6, y - 0.6, 1.2, 1.2)
    end
    vg.setStrokeColor(metal)
    vg.beginPath(); vg.moveTo(5, -57); vg.lineTo(16, -48); vg.lineTo(18, -28); vg.stroke()
    vg.beginPath()
    for i = 0, 3 do
      vg.moveTo(16.5, -44 + i * 4); vg.lineTo(19, -43 + i * 4)
    end
    vg.stroke()
    vg.pop()
  end

  -- Phase I gilded pectoral astrolabe
  vg.setStrokeColor(metal); vg.setLineWidth(0.85)
  vg.beginPath()
  for s = 0, 16 do
    local ang = 0.15 + (PI - 0.30) * (s / 16)
    local px, py = math_cos(ang) * 14, -6 + math_sin(ang) * 18
    if s == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
  vg.stroke()
  vg.beginPath()
  for i = 0, 4 do
    local ang = 0.25 + i * (PI - 0.5) / 4
    local x, y = math_cos(ang) * 14, -6 + math_sin(ang) * 18
    vg.moveTo(x, y); vg.lineTo(x * 1.15, y + 3)
  end
  vg.stroke()

  -- Phase II cracks + rising embers
  if isEnraged then
    vg.setStrokeColor(light); vg.setLineWidth(1.1)
    for side = -1, 1, 2 do
      vg.beginPath()
      vg.moveTo(side * 20, -31); vg.lineTo(side * 23, -26); vg.lineTo(side * 20, -23); vg.lineTo(side * 28, -17)
      vg.stroke()
      for i = 0, 3 do
        local p = (time * 0.35 + i / 4) % 1
        local x = side * (24 + math_sin(i + time) * 4)
        local y = 43 - p * 26
        vg.push()
        vg.mulAlpha((1 - p) * 0.65)
        vg.setFillColor(light)
        vg.beginPath(); vg.moveTo(x, y - 3); vg.lineTo(x + 1.4, y); vg.lineTo(x, y + 2); vg.lineTo(x - 1.4, y); vg.closePath(); vg.fill()
        vg.pop()
      end
    end
  end

  -- Phase III 6 floating breastplate shards + broken crown
  if isPhase3 then
    for i = 0, 5 do
      local a = time * 0.35 + i * (PI / 3)
      vg.push()
      vg.translate(math_cos(a) * 22, -7 + math_sin(a) * 12)
      vg.rotate(a)
      vg.setFillColor("#3c1834"); vg.setStrokeColor("#ffb9d5"); vg.setLineWidth(0.8)
      vg.beginPath(); vg.moveTo(0, -4); vg.lineTo(3, 0); vg.lineTo(0, 5); vg.lineTo(-2, 0); vg.closePath(); vg.fill(); vg.stroke()
      vg.pop()
    end
    vg.setStrokeColor("#e4c7ef"); vg.setLineWidth(1)
    for i = 0, 6 do
      local a = PI + 0.2 + i * (PI - 0.4) / 6
      local x, y = math_cos(a) * 29, -52 + math_sin(a) * 22
      vg.beginPath(); vg.moveTo(x * 0.94, y + 3); vg.lineTo(x, y - 5 - (i % 2) * 3); vg.lineTo(x * 1.06, y + 2); vg.stroke()
    end
  end

  vg.pop()
end

-- =========================================================================
-- GOTHIC LANTERNS & SPIRIT LATTICE (render.js:2069-2213)
-- =========================================================================
local function drawGothicLanterns(e, bob, fc, isEnraged)
  local list = e.lanterns
  if not list or #list == 0 then return end
  local n = #list

  -- 1. Spirit Lattice lasers between active adjacent lanterns
  if n > 1 then
    for i = 1, n do
      local la = list[i]
      local lb = list[(i % n) + 1]
      if la.active and lb.active then
        local lxA = math_cos(la.angle) * la.dist
        local lyA = math_sin(la.angle) * (la.dist * 0.48) + bob + (la.sway or 0)
        local lxB = math_cos(lb.angle) * lb.dist
        local lyB = math_sin(lb.angle) * (lb.dist * 0.48) + bob + (lb.sway or 0)
        local bp = (math_sin(fc * 0.2 + (i - 1)) + 1) * 0.5

        vg.setStrokeColor(isEnraged and { 1, 71 / 255, 87 / 255, 0.30 + bp * 0.35 } or { 0, 206 / 255, 201 / 255, 0.30 + bp * 0.35 })
        vg.setLineWidth(6.0 + bp * 2.5)
        vg.beginPath(); vg.moveTo(lxA, lyA); vg.lineTo(lxB, lyB); vg.stroke()
        vg.setStrokeColor(isEnraged and "#ff7675" or "#81ecec"); vg.setLineWidth(2.4); vg.stroke()
        vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.0); vg.stroke()

        local st = (fc * 0.035 + (i - 1) * 0.28) % 1
        vg.setFillColor("#ffffff")
        vg.fillCircle(lxA + (lxB - lxA) * st, lyA + (lyB - lyA) * st, 2.5, 8)
      end
    end
  end

  -- 2. Individual lantern cages + chains + HP arcs
  for i = 1, n do
    local l = list[i]
    if l.active then
      local lx = math_cos(l.angle) * l.dist
      local ly = math_sin(l.angle) * (l.dist * 0.48) + bob + (l.sway or 0)
      local lr = l.radius or 16

      vg.setStrokeColor(isEnraged and "rgba(255, 71, 87, 0.50)" or "rgba(0, 206, 201, 0.50)")
      vg.setLineWidth(1.8)
      vg.setLineDash(D_4_4, 0)
      vg.beginPath(); vg.moveTo(0, (-18 + bob) * BODY_SCALE); vg.lineTo(lx, ly - lr - 8); vg.stroke()
      vg.setLineDash(nil)

      vg.push()
      vg.translate(lx, ly)
      if (l.hitFlash or 0) > 0 then
        vg.setFillColor("#ffffff")
        vg.fillCircle(0, 0, lr + 3, 18)
      else
        vg.setFillColor(isEnraged and "#2c080d" or "#0d1821")
        vg.setStrokeColor(isEnraged and "#ff4757" or "#00cec9"); vg.setLineWidth(1.8)
        vg.beginPath()
        vg.moveTo(-lr * 0.7, -lr); vg.lineTo(lr * 0.7, -lr); vg.lineTo(lr * 0.9, lr * 0.65)
        vg.lineTo(0, lr * 1.25); vg.lineTo(-lr * 0.9, lr * 0.65); vg.closePath()
        vg.fill(); vg.stroke()

        vg.beginPath()
        vg.moveTo(-lr * 0.35, -lr); vg.lineTo(-lr * 0.45, lr * 0.65)
        vg.moveTo(lr * 0.35, -lr); vg.lineTo(lr * 0.45, lr * 0.65)
        vg.moveTo(0, -lr); vg.lineTo(0, lr * 1.25)
        vg.stroke()

        vg.setFillColor(isEnraged and "#ff4757" or "#81ecec")
        vg.beginPath(); vg.moveTo(0, -lr - 6); vg.lineTo(4, -lr); vg.lineTo(-4, -lr); vg.closePath(); vg.fill()

        local wR = lr * 0.62
        useRad(0, 0, 1, 0, 0, wR, isEnraged and G.lanternEnraged or G.lanternNormal)
        vg.fillCircle(0, 0, wR, 16)
        vg.setFillGradient(nil)

        local wAng = fc * 0.12 + (l.flickerPhase or 0)
        vg.setFillColor("#ffffff")
        vg.fillCircle(math_cos(wAng) * wR * 0.5, math_sin(wAng) * wR * 0.5, 2.4, 8)

        local hpPct = clamp01((l.hp or 0) / math_max(1, l.maxHp or 1))
        if hpPct > 0.005 then
          vg.setStrokeColor("#2ecc71"); vg.setLineWidth(2.4)
          vg.beginPath(); vg.arc(0, 0, lr + 6, -PI * 0.5, -PI * 0.5 + TAU * hpPct, false, 20); vg.stroke()
        end
      end
      vg.pop()
    end
  end
end

-- =========================================================================
-- TRIAD CLONES (render.js:3524-3590)
-- =========================================================================
local function drawTriadClones(e, fc)
  local list = e.triadClones
  if not list or #list == 0 then return end
  for i = 1, #list do
    local clone = list[i]
    local sa = clone.slashAngle or 0
    local cFacing = (math_cos(sa) >= 0) and 1 or -1
    local cBob = math_sin(fc * 0.12) * 4

    vg.push()
    vg.translate(clone.x, clone.y)
    vg.mulAlpha((clone.alpha ~= nil) and clone.alpha or 1.0)
    vg.scale(cFacing, 1)

    vg.push()
    vg.scale(BODY_SCALE, BODY_SCALE)
    drawReaperShadow(e, cBob, false, 0)
    drawSpectralWings(e, cBob, false, false, 0, 0.95)
    vg.setFillColor("rgba(4, 24, 34, 0.75)")
    vg.setStrokeColor("#00cec9"); vg.setLineWidth(1.8)
    vg.fillEllipse(0, -6 + cBob, 26, 44, 0, 22)
    vg.strokeEllipse(0, -6 + cBob, 26, 44, 0, 22)
    drawMaskAndEyes(e, cBob, fc, false, false, 0)
    vg.push()
    vg.translate(28, -12 + cBob); vg.rotate(0.35)
    scythe.drawOrnateScythe(CLONE_BOSS, 0, false, false, 0, fc)
    vg.pop()
    vg.pop()

    if not clone.slashed then
      local relAng = (cFacing == -1) and (PI - sa) or sa
      local arc = PI * 0.45
      vg.setFillColor("rgba(0, 206, 201, 0.16)")
      vg.setStrokeColor("rgba(129, 236, 236, 0.75)"); vg.setLineWidth(2.0)
      vg.beginPath(); vg.moveTo(0, 0); vg.arc(0, 0, 175, relAng - arc * 0.5, relAng + arc * 0.5, false, 24); vg.closePath()
      vg.fill(); vg.stroke()
    end

    vg.pop()
  end
end

-- =========================================================================
-- 4-ACT SPAWN INTRO BODY (render.js:231-572)
-- =========================================================================
local function drawReaperIntroBody(e, fc, progress)
  -- ACT 1 (0.00 .. 0.25): Sepulchral Seal & Summoning Vortex
  if progress < 0.25 then
    local act1 = progress / 0.25
    local runeAng = e.introRuneAngle or (fc * 0.03)
    local vigR = 40 + act1 * 80

    useRad(0, 38, 4, 0, 38, vigR * 1.5, G.introVignette)
    vg.fillRect(-vigR * 1.5, -vigR, vigR * 3, vigR * 2.5)
    vg.setFillGradient(nil)

    vg.push()
    vg.translate(0, 40); vg.scale(1, 0.44)
    local sealR = 35 + act1 * 60
    useRad(0, 0, 4, 0, 0, sealR, G.introSeal1)
    vg.fillCircle(0, 0, sealR, 30)
    vg.setFillGradient(nil)

    vg.setStrokeColor("#00cec9"); vg.setLineWidth(2.8); vg.strokeCircle(0, 0, sealR, 30)
    vg.setStrokeColor("#81ecec"); vg.setLineWidth(1.4); vg.strokeCircle(0, 0, sealR * 0.78, 26)

    vg.setFillColor("#ffffff")
    for g = 0, 9 do
      local ga = runeAng + g * (TAU / 10)
      vg.fillRect(math_cos(ga) * sealR * 0.89 - 2, math_sin(ga) * sealR * 0.89 - 2, 4, 4)
    end

    vg.setStrokeColor("rgba(0, 206, 201, 0.65)"); vg.setLineWidth(1.8)
    vg.beginPath()
    for p = 0, 4 do
      local pa = runeAng + p * (PI * 4 / 5)
      local px, py = math_cos(pa) * sealR * 0.75, math_sin(pa) * sealR * 0.75
      if p == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.closePath(); vg.stroke()

    vg.setStrokeColor("rgba(129, 236, 236, 0.45)"); vg.setLineWidth(1.6)
    for s = 0, 3 do
      local sBase = -runeAng * 2 + s * (PI * 0.5)
      vg.beginPath()
      for step = 0, 11 do
        local sr = sealR * (1 - step / 12)
        local sa = sBase + step * 0.28
        local sx, sy = math_cos(sa) * sr, math_sin(sa) * sr
        if step == 0 then vg.moveTo(sx, sy) else vg.lineTo(sx, sy) end
      end
      vg.stroke()
    end
    vg.pop()

    vg.push()
    vg.mulAlpha(act1 * 0.35)
    vg.setFillColor("#020509")
    vg.fillEllipse(0, -6, 20, 36, 0, 20)
    vg.pop()
    return
  end

  -- ACT 2 (0.25 .. 0.50): Scythe Impact & Lantern Awakening
  if progress < 0.50 then
    local act2 = (progress - 0.25) / 0.25

    vg.push()
    vg.translate(0, 40); vg.scale(1, 0.44)
    useRad(0, 0, 4, 0, 0, 95, G.introSeal2)
    vg.fillCircle(0, 0, 95, 32)
    vg.setFillGradient(nil)
    vg.setStrokeColor("#00cec9"); vg.setLineWidth(3.2); vg.strokeCircle(0, 0, 95, 32)

    if e.introScytheEmbedded or act2 >= 0.35 then
      vg.setStrokeColor("#ffffff"); vg.setLineWidth(2.2)
      vg.beginPath()
      for ci = 1, #CRACK_ANGLES do
        local ca = CRACK_ANGLES[ci]
        local cLen = 45 + math_sin(ca * 5) * 25
        vg.moveTo(18, 0)
        vg.lineTo(18 + math_cos(ca) * cLen * 0.55 + math_sin(ca * 12) * 8, math_sin(ca) * cLen * 0.55)
        vg.lineTo(18 + math_cos(ca) * cLen, math_sin(ca) * cLen)
      end
      vg.stroke()
      vg.setStrokeColor("#00cec9"); vg.setLineWidth(4.5)
      vg.beginPath()
      for ci = 1, #CRACK_ANGLES do
        local ca = CRACK_ANGLES[ci]
        local cLen = 45 + math_sin(ca * 5) * 25
        vg.moveTo(18, 0); vg.lineTo(18 + math_cos(ca) * cLen, math_sin(ca) * cLen)
      end
      vg.stroke()
    end
    vg.pop()

    -- Vertical energy column
    local colW = 36 + math_sin(fc * 0.2) * 6
    useLin(-colW, 0, colW, 0, G.introColumn)
    vg.fillRect(-colW, -160, colW * 2, 200)
    vg.setFillGradient(nil)

    -- Emerging lanterns
    if e.lanterns then
      for i = 1, #e.lanterns do
        local l = e.lanterns[i]
        local lx = math_cos(l.angle) * (l.dist * act2)
        local ly = math_sin(l.angle) * (l.dist * 0.48 * act2)
        vg.setStrokeColor("rgba(0, 206, 201, 0.75)"); vg.setLineWidth(2.2)
        vg.setLineDash(D_5_5, 0)
        vg.beginPath(); vg.moveTo(0, 30); vg.lineTo(lx, ly); vg.stroke()
        vg.setLineDash(nil)

        vg.setFillColor("#0d1821"); vg.fillRect(lx - 6, ly - 8, 12, 16)
        vg.setStrokeColor("#00cec9"); vg.setLineWidth(1.6); vg.strokeRect(lx - 6, ly - 8, 12, 16)
        vg.setFillColor("#81ecec"); vg.fillCircle(lx, ly, 4, 10)
      end
    end

    -- Falling / embedded monumental scythe
    local scytheY = (e.introScytheY ~= nil) and e.introScytheY or (-600 * math_max(0, 1 - act2 * 2.8))
    vg.push()
    vg.translate(18 - 36, math_min(22, scytheY) + 10)
    vg.rotate(0.24)
    vg.scale(BODY_SCALE, BODY_SCALE)
    scythe.drawOrnateScythe(INTRO_FAKE_BOSS, 0, false, false, 0, fc)
    vg.pop()

    -- Condensing silhouette & piercing eyes
    vg.push()
    vg.mulAlpha(0.35 + act2 * 0.55)
    vg.setFillColor("#020509")
    vg.fillEllipse(0, -10, 26, 46, 0, 20)
    if act2 > 0.35 then
      local ef = math_sin(fc * 0.3) * 3
      vg.setFillColor("#00cec9")
      vg.fillEllipse(-6, -26, 4 + ef * 0.5, 2.5, 0.2, 10)
      vg.fillEllipse(6, -26, 4 + ef * 0.5, 2.5, -0.2, 10)
      vg.setFillColor("#ffffff")
      vg.fillRect(-7, -27, 2, 2); vg.fillRect(5, -27, 2, 2)
      vg.setStrokeColor("rgba(129, 236, 236, 0.85)"); vg.setLineWidth(2.4)
      vg.beginPath()
      vg.moveTo(-6, -26); vg.lineTo(-24 - ef * 2, -30)
      vg.moveTo(6, -26); vg.lineTo(24 + ef * 2, -30)
      vg.stroke()
    end
    vg.pop()
    return
  end

  -- ACT 3 (0.50 .. 0.75): Unfolding Seraph of Death
  if progress < 0.75 then
    local act3 = (progress - 0.50) / 0.25
    local wingSpan = 0.35 + act3 * 1.05
    local flap = math_sin(fc * 0.08) * 0.12 * (1 - act3 * 0.3)
    local bob = math_sin(fc * 0.08) * 4

    vg.setFillColor({ 3 / 255, 10 / 255, 18 / 255, (1 - act3) * 0.55 })
    vg.fillEllipse(0, 0, 75, 95, 0, 28)

    vg.push()
    vg.scale(BODY_SCALE, BODY_SCALE)
    drawReaperShadow(e, bob, false, 0)
    drawSpectralWings(e, bob, false, false, flap, wingSpan)
    drawEclipseHalo(e, bob, fc, false, false, false, 0)
    drawDorsalSpineAndBackRibs(bob, false, false, 0)
    drawReaperRobe(e, bob, fc, false, false, 0, 0)
    drawSoulNexusCore(bob, fc, false, false, 0, false)
    drawFrontRibcageArmor(bob, false, false, 0)
    drawReaperArmsAndGauntlets(bob, false, 0)
    drawMaskAndEyes(e, bob, fc, false, false, 0)
    scythe.drawOrnateScythe(e, bob, false, false, 0, fc)
    drawReaperRegalia(bob, fc, false, false, false, 0)
    vg.pop()
    drawGothicLanterns(e, bob, fc, false)
    return
  end

  -- ACT 4 (0.75 .. 1.00): Judgment Sweep & Mist Clear
  local act4 = (progress - 0.75) / 0.25
  local flap = math_sin(fc * 0.08) * 0.08
  local bob = math_sin(fc * 0.08) * 4

  vg.setStrokeColor({ 0, 206 / 255, 201 / 255, math_max(0, (1 - act4) * 0.65) })
  vg.setLineWidth(3.5)
  vg.strokeCircle(0, 0, 80 + act4 * 380, 44)

  if act4 > 0.005 then
    vg.setStrokeColor("rgba(0, 206, 201, 0.85)"); vg.setLineWidth(4.2)
    vg.beginPath(); vg.arc(0, 0, 210, -PI * 0.5, -PI * 0.5 + TAU * act4, false, 40); vg.stroke()
    vg.setStrokeColor("#ffffff"); vg.setLineWidth(2.0); vg.stroke()
  end

  vg.push()
  vg.scale(BODY_SCALE, BODY_SCALE)
  drawReaperShadow(e, bob, false, 0)
  drawSpectralWings(e, bob, false, false, flap, 1.45)
  drawEclipseHalo(e, bob, fc, false, false, false, 0)
  drawDorsalSpineAndBackRibs(bob, false, false, 0)
  drawReaperRobe(e, bob, fc, false, false, 0, 0)
  drawSoulNexusCore(bob, fc, false, false, 0, false)
  drawFrontRibcageArmor(bob, false, false, 0)
  drawReaperArmsAndGauntlets(bob, false, 0)
  drawMaskAndEyes(e, bob, fc, false, false, 0)
  scythe.drawOrnateScythe(e, bob, false, false, 0, fc)
  drawReaperRegalia(bob, fc, false, false, false, 0)
  vg.pop()
  drawGothicLanterns(e, bob, fc, false)
end

-- =========================================================================
-- MASTER ENTRY (render.js:3602-3736)
-- =========================================================================
function M.draw(e, frameCount, world)
  if not e then return end
  local fc = frameCount or 0
  local mobAlpha = world and deathAnimation.getMobFadeAlpha(world) or 1.0
  if mobAlpha <= 0.001 then return end

  vg.push()
  vg.setIdentity()
  vg.setAlpha(mobAlpha)

  -- 1. 6-second Spawn Intro
  if e.actionState == "SPAWN_INTRO" then
    local dur = e.introDuration or INTRO_DURATION
    local progress = clamp01(1 - ((e.introTimer or 0) / math_max(1, dur)))
    vg.push()
    vg.translate(e.x or 0, e.y or 0)
    if (e.facing or 1) == -1 then vg.scale(-1, 1) end
    fx.drawReaperIntroRitual(progress)
    drawReaperIntroBody(e, fc, progress)
    fx.drawReaperIntroDischarge(progress)
    vg.pop()
    vg.pop()
    return
  end

  local pc = e.phaseCinematic
  local morph = pc and (pc.morphProgress or 0) or (e.transformationProgress or 0)
  local targetPhase = pc and pc.phase or (e.isPhase3 and 3 or (e.isEnraged and 2 or 1))
  local isVuln = e.isVulnerable == true or e.actionState == "RECOVERY"
  local isEnraged = (e.isEnraged == true) or (e.isPhase3 == true) or (targetPhase >= 2 and morph > 0.05)
  local isPhase3 = (e.isPhase3 == true) or (targetPhase == 3 and morph > 0.05)
  local st = e.actionState
  local isWindup = (st == "WINDUP_RANGED" or st == "WINDUP" or st == "WINDUP_BOOMERANG"
    or st == "WINDUP_EXECUTION" or st == "WINDUP_SOUL_WELLS" or st == "WINDUP_TRIAD_SLASH")
  local isHarvest = (st == "VORTEX_HARVEST")
  local isAimingBlink = (st == "BLINK_AIM")
  local collapseProg = e.collapseProgress or 0
  local bob = isVuln and (22 + collapseProg * 6) or (e.floatBob or 0)

  -- 2. LAYER 1: Absolute world-space elements (no facing flip, 1.0x scale)
  fx.drawReaperRanged(e, fc)
  fx.drawSoulWells(e, fc)
  scythe.drawBoomerangScythe(e, fc)
  drawTriadClones(e, fc)
  fx.drawSoulShards(e, fc)
  fx.drawDeathTollRings(e, fc)
  fx.drawDeathTollBell(e, fc)
  fx.drawVeilCleaves(e, fc)
  fx.drawPurgatoryChains(e, fc)
  fx.drawSinnerShadow(e, fc)
  fx.drawWallOfRestless(e, fc)

  -- 3. LAYER 2: Boss-centered world-space elements (no facing flip, 1.0x scale)
  vg.push()
  vg.translate(e.x or 0, e.y or 0)
  if isHarvest then fx.drawHarvestField(e, fc) end
  fx.drawSoulScytheAimLines(e, fc)
  fx.drawBlinkAimIndicator(e, fc)
  fx.drawSoulTetherBeam(e, bob, world, fc)
  drawGhostTrail(e)
  drawAfterImages(e)
  drawEyeTrails(e)
  drawGothicLanterns(e, bob, fc, isEnraged)
  if isVuln then fx.drawRecoveryGliph(e, fc) end
  vg.pop()

  -- 4. LAYER 3: Body at BODY_SCALE = 1.20 with facing flip
  vg.push()
  vg.translate(e.x or 0, e.y or 0)
  if (e.facing or 1) == -1 then vg.scale(-1, 1) end
  vg.scale(BODY_SCALE, BODY_SCALE)

  if isAimingBlink then
    vg.mulAlpha(0.65 + math_sin(fc * 0.3) * 0.25)
  end
  if isWindup or isHarvest then
    vg.translate(math_sin(fc * 7.13) * 1.75, math_cos(fc * 9.37) * 1.75)
  end
  if e.tilt and e.tilt ~= 0 then
    vg.rotate(e.tilt)
  end

  drawReaperShadow(e, bob, isVuln, collapseProg)

  if pc and morph > 0.05 then
    local soulAlpha = math_sin(morph * PI) * 0.65
    local ar, ag, ab = 162 / 255, 155 / 255, 254 / 255
    if targetPhase == 3 then ar, ag, ab = 223 / 255, 230 / 255, 233 / 255 end
    local r = 130 * (0.8 + 0.45 * morph)
    dynAuraRad.x0, dynAuraRad.y0 = 0, -20 + bob
    dynAuraRad.x1, dynAuraRad.y1, dynAuraRad.r1 = 0, -20 + bob, r
    dynAuraRad.colors[1][1], dynAuraRad.colors[1][2], dynAuraRad.colors[1][3], dynAuraRad.colors[1][4] = ar, ag, ab, soulAlpha * 0.45
    dynAuraRad.colors[2][1], dynAuraRad.colors[2][2], dynAuraRad.colors[2][3], dynAuraRad.colors[2][4] = ar, ag, ab, soulAlpha * 0.15
    dynAuraRad.colors[3][1], dynAuraRad.colors[3][2], dynAuraRad.colors[3][3], dynAuraRad.colors[3][4] = ar, ag, ab, 0
    vg.setFillGradient(dynAuraRad)
    vg.fillCircle(0, -20 + bob, r, 32)
    vg.setFillGradient(nil)
  end

  drawSpectralWings(e, bob, isVuln, isEnraged, e.wingFlap or 0, nil)
  drawEclipseHalo(e, bob, fc, isVuln, isEnraged, isPhase3, collapseProg)
  drawDorsalSpineAndBackRibs(bob, isVuln, isEnraged, collapseProg)
  drawReaperRobe(e, bob, fc, isVuln, isEnraged, e.tilt or 0, collapseProg)
  drawSoulNexusCore(bob, fc, isVuln, isEnraged, collapseProg, isPhase3)
  drawFrontRibcageArmor(bob, isVuln, isEnraged, collapseProg)

  if not e.isUnarmed then
    drawReaperArmsAndGauntlets(bob, isEnraged, collapseProg)
  end

  drawMaskAndEyes(e, bob, fc, isVuln, isEnraged, collapseProg)
  drawReaperRegalia(bob, fc, isVuln, isEnraged, isPhase3, collapseProg)

  if e.isUnarmed then
    scythe.drawUnarmedSoulFlames(e, bob, fc)
  else
    scythe.drawOrnateScythe(e, bob, isVuln, isEnraged, collapseProg, fc)
    if e.hasDualScythes or isPhase3 then
      scythe.drawOffhandScythe(e, bob, isVuln, isEnraged, collapseProg, fc)
    end
  end

  vg.pop()
  vg.pop()
end

return M
