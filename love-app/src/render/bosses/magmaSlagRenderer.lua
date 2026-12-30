-- Exclusive Boss 2 Summon: MAGMA_SLAG (Escória Telúrica)
-- Zero-GC procedural GPU vector renderer matching Ignis Lithos's Neo-Arcana
-- dark-basalt & molten-magma art direction (faceted obsidian plates over a
-- pulsing ember core, cyclopean slit eye, orbiting cinders & IGNITE blast telegraph).

local vg = require("src.render.vg")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local PI = math.pi
local TAU = PI * 2

local function makeLinDesc(compiled)
  return {
    type = 1, x0 = 0, y0 = 0, x1 = 0, y1 = 1, r0 = 0, r1 = 1,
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

local BASALT_SHELL_GRAD = makeLinDesc(vg.compileStops({
  { 0.00, "#4d405e" },
  { 0.52, "#241d2e" },
  { 1.00, "#15111c" },
}))

local MAGMA_CORE_GRAD = makeRadDesc(vg.compileStops({
  { 0.00, "#fff5cc" },
  { 0.45, "#ff9f1a" },
  { 0.85, "#d63031" },
  { 1.00, "rgba(214, 48, 49, 0)" },
}))

local IGNITE_RING_GRAD = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 107, 53, 0.34)" },
  { 0.72, "rgba(214, 58, 34, 0.14)" },
  { 1.00, "rgba(214, 58, 34, 0)" },
}))

local UNDERGLOW_GRAD = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 130, 38, 0.42)" },
  { 0.60, "rgba(214, 62, 22, 0.18)" },
  { 1.00, "rgba(180, 40, 10, 0)" },
}))

local function strokeDashedEllipse(cx, cy, rx, ry, dashCount, duty)
  local step = TAU / dashCount
  local span = step * duty
  vg.beginPath()
  for i = 0, dashCount - 1 do
    local a0 = i * step
    local am = a0 + span * 0.5
    local a1 = a0 + span
    vg.moveTo(cx + cos(a0) * rx, cy + sin(a0) * ry)
    vg.lineTo(cx + cos(am) * rx, cy + sin(am) * ry)
    vg.lineTo(cx + cos(a1) * rx, cy + sin(a1) * ry)
  end
  vg.stroke()
end

local DEATH_SHARDS = {
  { ang = -2.35, dist = 18, w = 7.5, h = 5.5, spin = -2.8 },
  { ang = -1.20, dist = 21, w = 6.0, h = 4.6, spin =  3.4 },
  { ang = -0.25, dist = 20, w = 8.0, h = 5.2, spin =  2.3 },
  { ang =  0.85, dist = 17, w = 6.5, h = 4.8, spin = -3.1 },
  { ang =  2.20, dist = 19, w = 7.0, h = 5.0, spin =  2.6 },
}

local function drawSlagBody(r, fc, seed, variant, fuseP, isIgniting, eyeAlpha)
  local sc = r / 16
  local pulse = sin(fc * (isIgniting and 0.62 or 0.16) + seed) * 0.5 + 0.5
  local clench = fuseP * 3.8
  local hoodTilt = (variant == 2) and -0.05 or ((variant == 3) and 0.05 or 0)

  -- Subtle volcanic underglow beneath base
  vg.setFillGradient(setRad(UNDERGLOW_GRAD, 0, 10 * sc, 1, 0, 10 * sc, (16 + pulse * 3 + fuseP * 6) * sc))
  vg.fillEllipse(0, 10 * sc, (16 + pulse * 3 + fuseP * 6) * sc, (7 + fuseP * 2.5) * sc, 0, 18)
  vg.setFillGradient(nil)

  -- Exposed molten core pulsing between the basalt armor slabs
  local coreR = (11.5 + pulse * 1.4 + fuseP * 2.6) * sc
  vg.setFillGradient(setRad(MAGMA_CORE_GRAD, 0, 0, 1 * sc, 0, 0, coreR))
  vg.fillCircle(0, 0, coreR, 18)
  vg.setFillGradient(nil)

  -- Two articulated lateral pincer basalt slabs (clench inward as fuse rises)
  for side = -1, 1, 2 do
    vg.push()
    vg.scale(side, 1)
    vg.translate((-8.8 + clench) * sc, (1.5 - pulse * 0.6) * sc)
    vg.rotate(-0.14 - fuseP * 0.24)
    vg.beginPath()
    vg.moveTo(-1.0 * sc, -9.5 * sc)
    vg.lineTo(4.2 * sc, -6.0 * sc)
    vg.lineTo(5.6 * sc, 3.8 * sc)
    vg.lineTo(1.2 * sc, 10.6 * sc)
    vg.lineTo(-4.6 * sc, 7.2 * sc)
    vg.lineTo(-6.2 * sc, -1.8 * sc)
    vg.closePath()
    vg.setFillGradient(setLin(BASALT_SHELL_GRAD, -5 * sc, -9 * sc, 5 * sc, 10 * sc))
    vg.fill()
    vg.setFillGradient(nil)
    vg.setStrokeColor("#0d0e14")
    vg.setLineWidth(1.2)
    vg.stroke()

    -- Hot inner magma crack rim bevel
    vg.setStrokeColor(isIgniting and "#ffd272" or "#ff7b24")
    vg.setLineWidth(isIgniting and 1.35 or 1.0)
    vg.beginPath()
    vg.moveTo(3.8 * sc, -4.8 * sc)
    vg.lineTo(4.8 * sc, 3.2 * sc)
    vg.lineTo(1.4 * sc, 8.8 * sc)
    vg.stroke()

    -- Antique gold outer rim micro-filigree (Reliquary cohesion)
    vg.setStrokeColor(isIgniting and "#ecd18c" or "#cfb067", 0.85)
    vg.setLineWidth(0.9)
    vg.beginPath()
    vg.moveTo(-5.4 * sc, -1.6 * sc)
    vg.lineTo(-1.0 * sc, -8.8 * sc)
    vg.lineTo(3.4 * sc, -5.8 * sc)
    vg.stroke()
    vg.pop()
  end

  -- Upper crown hood slab (4 strictly convex quads echoing Ignis Lithos's obelisk head, tri == 0)
  vg.push()
  if hoodTilt ~= 0 then vg.rotate(hoodTilt) end
  local crownH = (variant == 2) and -16.8 or ((variant == 3) and -15.6 or -14.8)
  vg.setFillGradient(setLin(BASALT_SHELL_GRAD, -6 * sc, crownH * sc, 7 * sc, 4 * sc))
  vg.beginPath()
  vg.moveTo(0, crownH * sc); vg.lineTo(-8.8 * sc, -6.2 * sc); vg.lineTo(-2.2 * sc, -5.2 * sc); vg.lineTo(0, -6.8 * sc)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(-8.8 * sc, -6.2 * sc); vg.lineTo(-6.2 * sc, 3.2 * sc); vg.lineTo(-2.6 * sc, 1.4 * sc); vg.lineTo(-2.2 * sc, -5.2 * sc)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(0, crownH * sc); vg.lineTo(0, -6.8 * sc); vg.lineTo(2.2 * sc, -5.2 * sc); vg.lineTo(8.8 * sc, -6.2 * sc)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(8.8 * sc, -6.2 * sc); vg.lineTo(2.2 * sc, -5.2 * sc); vg.lineTo(2.6 * sc, 1.4 * sc); vg.lineTo(6.2 * sc, 3.2 * sc)
  vg.closePath(); vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor("#0c0912")
  vg.setLineWidth(1.25)
  vg.beginPath()
  vg.moveTo(0, crownH * sc); vg.lineTo(8.8 * sc, -6.2 * sc); vg.lineTo(6.2 * sc, 3.2 * sc)
  vg.lineTo(2.6 * sc, 1.4 * sc); vg.lineTo(2.2 * sc, -5.2 * sc); vg.lineTo(0, -6.8 * sc)
  vg.lineTo(-2.2 * sc, -5.2 * sc); vg.lineTo(-2.6 * sc, 1.4 * sc); vg.lineTo(-6.2 * sc, 3.2 * sc)
  vg.lineTo(-8.8 * sc, -6.2 * sc); vg.closePath(); vg.stroke()

  -- Antique gold crest trim along crown upper bevel
  vg.setStrokeColor(isIgniting and "#fff0bf" or "#cfb067", 0.90)
  vg.setLineWidth(0.95)
  vg.beginPath()
  vg.moveTo(-7.6 * sc, -6.0 * sc); vg.lineTo(0, (crownH + 0.6) * sc); vg.lineTo(7.6 * sc, -6.0 * sc)
  vg.stroke()

  -- Glowing crown fissure line
  vg.setStrokeColor(isIgniting and "#fff5cc" or "#ff7b24")
  vg.setLineWidth(isIgniting and 1.4 or 1.0)
  vg.beginPath()
  vg.moveTo(0, (crownH + 2.4) * sc)
  vg.lineTo(0, -7.2 * sc)
  vg.stroke()
  vg.pop()

  -- Bottom obsidian wedge / anchor keel
  vg.beginPath()
  vg.moveTo(-4.8 * sc, 6.2 * sc)
  vg.lineTo(4.8 * sc, 6.2 * sc)
  vg.lineTo(0, 12.8 * sc)
  vg.closePath()
  vg.setFillGradient(setLin(BASALT_SHELL_GRAD, -4 * sc, 6 * sc, 4 * sc, 12 * sc))
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor("#0d0e14")
  vg.setLineWidth(1.1)
  vg.stroke()

  -- Cyclopean glowing vertical slit eye (mini Ignis Lithos echo)
  if eyeAlpha > 0.02 then
    vg.push()
    vg.mulAlpha(eyeAlpha)
    vg.setFillColor(isIgniting and "#fff5cc" or "#ff9f1a")
    vg.fillEllipse(0, -1.2 * sc, (3.1 + fuseP * 1.1) * sc, (4.8 + pulse * 0.6) * sc, 0, 12)
    vg.setFillColor("#fffdf0")
    vg.fillEllipse(0, -1.2 * sc, (1.1 + fuseP * 0.8) * sc, (3.4 + fuseP * 0.5) * sc, 0, 10)
    vg.pop()
  end
end

function M.draw(e, frameCount, alpha)
  if not e or e.dead then return end
  local prevAlpha = vg.getAlpha()
  local effAlpha = prevAlpha * (alpha or 1.0)
  if effAlpha <= 0.005 then return end

  local fc = frameCount or 0
  local seed = e.seed or 0
  local r = e.radius or 16
  local facing = (e.facing == -1) and -1 or 1
  local variant = ((tonumber(e.slagVariant) or 1) - 1) % 3 + 1
  local isIgniting = (e.slagState == "IGNITE")
  local fuseP = 0
  if isIgniting then
    fuseP = max(0, min(1, 1 - (e.slagFuse or 0) / max(1, e.slagFuseMax or 28)))
  end

  vg.setAlpha(effAlpha)

  -- Ground-level 2.5D elliptical blast telegraph during IGNITE fuse (zero-GC)
  if isIgniting then
    local blastRx = 68
    local blastRy = blastRx * 0.74
    local fillRx = blastRx * (0.28 + 0.72 * fuseP)
    local fillRy = blastRy * (0.28 + 0.72 * fuseP)
    local by = e.y + 4

    vg.setFillColor("#18090c", 0.24 + fuseP * 0.14)
    vg.fillEllipse(e.x, by, blastRx, blastRy, 0, 26)
    vg.setFillGradient(setRad(IGNITE_RING_GRAD, e.x, by, 4, e.x, by, blastRx))
    vg.fillEllipse(e.x, by, blastRx, blastRy, 0, 26)
    vg.setFillGradient(nil)

    vg.setFillColor(1.0, 0.42 + fuseP * 0.35, 0.16, 0.14 + fuseP * 0.24)
    vg.fillEllipse(e.x, by, fillRx, fillRy, 0, 22)

    local cLen = blastRx * (0.26 + 0.56 * fuseP)
    vg.beginPath()
    for ci = 0, 3 do
      local ca = 0.52 + ci * (PI * 0.5) + seed * 0.3
      local cs, sn = cos(ca), sin(ca)
      vg.moveTo(e.x + cs * 10, by + sn * 7.4)
      vg.lineTo(e.x + cs * cLen, by + sn * cLen * 0.74)
    end
    vg.setStrokeColor("#0c0912", 0.78); vg.setLineWidth(2.6); vg.stroke()
    vg.setStrokeColor(fuseP > 0.72 and "#fff2b2" or "#ff8a24", 0.65 + fuseP * 0.32); vg.setLineWidth(1.1); vg.stroke()

    vg.setStrokeColor("#0c0912", 0.72)
    vg.setLineWidth(3.4)
    strokeDashedEllipse(e.x, by, blastRx, blastRy, 22, 0.58)
    vg.setStrokeColor(fuseP > 0.72 and "#fff2b2" or "#ff9f1a", 0.94)
    vg.setLineWidth(1.8 + fuseP * 0.9)
    strokeDashedEllipse(e.x, by, blastRx, blastRy, 22, 0.58)

    vg.setStrokeColor("#ff6b35", 0.88)
    vg.setLineWidth(1.3)
    vg.strokeEllipse(e.x, by, fillRx, fillRy, 0, 22)
  end

  local bobY = sin(fc * 0.22 + seed) * 2.2
  local jitterX = 0
  if isIgniting then
    local amp = 1.2 + fuseP * 1.8
    jitterX = sin(fc * 1.4 + seed) * amp
    bobY = bobY + cos(fc * 1.7 + seed) * (amp * 0.5)
  end
  local swell = 1 + fuseP * 0.16

  vg.push()
  vg.translate(e.x + jitterX, e.y + bobY)
  vg.scale(facing * swell, swell)

  drawSlagBody(r, fc, seed, variant, fuseP, isIgniting, 1.0)

  -- Two deterministic orbiting ember cinders (zero allocations)
  for k = 0, 1 do
    local ang = fc * (isIgniting and 0.19 or 0.085) + seed + k * PI
    local ox = cos(ang) * (r + 5.5 + fuseP * 3.0)
    local oy = sin(ang) * ((r * 0.45) + 2.0) - 2.0
    vg.setFillColor(isIgniting and "#fff2b2" or "#ff9f1a")
    vg.fillCircle(ox, oy, isIgniting and 2.5 or 1.8, 6)
  end

  -- Hit-flash silhouette overlay (kept subtle so basalt armor plates stay legible under bloom)
  if (e.hitFlash or 0) > 0 then
    vg.setFillColor(1, 0.96, 0.86, 0.36)
    vg.fillEllipse(0, -1, r * 0.88, r * 0.96, 0, 14)
  end

  vg.pop()
  vg.setAlpha(prevAlpha)
end

function M.drawDying(de, t, mobAlpha)
  if not de then return end
  local tc = max(0, min(1, t or 0))
  local fade = max(0, 1 - tc)
  local prevAlpha = vg.getAlpha()
  local effAlpha = prevAlpha * fade * (mobAlpha or 1.0)
  if effAlpha <= 0.005 then return end

  local r = de.radius or 16
  local facing = (de.facing == -1) and -1 or 1
  local sc = max(0.20, 1 - tc * 0.72)

  vg.setAlpha(effAlpha)
  vg.push()
  vg.translate(de.x, de.y + tc * 6)
  vg.scale(facing, 1)

  -- Cooling molten core shrinking smoothly
  local coreR = r * 0.78 * sc
  vg.setFillGradient(setRad(MAGMA_CORE_GRAD, 0, 0, 0.5, 0, 0, coreR))
  vg.fillCircle(0, 0, coreR, 14)
  vg.setFillGradient(nil)

  -- Five crumbling basalt shell fragments flying outward deterministically
  for i = 1, #DEATH_SHARDS do
    local sh = DEATH_SHARDS[i]
    local d = tc * sh.dist
    local sx = cos(sh.ang) * d
    local sy = sin(sh.ang) * d * 0.65 - sin(tc * PI) * 7 + tc * tc * 11
    vg.push()
    vg.translate(sx, sy)
    vg.rotate(tc * sh.spin)
    vg.beginPath()
    vg.moveTo(-sh.w * 0.5, -sh.h * 0.38)
    vg.lineTo(sh.w * 0.45, -sh.h * 0.5)
    vg.lineTo(sh.w * 0.52, sh.h * 0.32)
    vg.lineTo(-sh.w * 0.38, sh.h * 0.48)
    vg.closePath()
    vg.setFillColor("#241d2e")
    vg.fill()
    vg.setStrokeColor(i % 2 == 0 and "#cfb067" or "#0c0912")
    vg.setLineWidth(1.1)
    vg.stroke()
    vg.pop()
  end

  vg.pop()
  vg.setAlpha(prevAlpha)
end

return M
