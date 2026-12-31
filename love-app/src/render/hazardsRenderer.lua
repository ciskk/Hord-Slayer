-- World Hazards, Puddles, Boss Telegraphs, Boss Shockwaves, Boomerang Boss Projectiles & Typed Enemy Bullets Renderer

local staffRenderer = require("src.render.projectiles.staffRenderer")
local kaelHero = require("src.render.heroes.kael")
local valeriaHero = require("src.render.heroes.valeria")
local vg = require("src.render.vg")
local ignisUlt = require("src.render.ignisUlt")
local graphicsQuality = require("src.core.graphicsQuality")
local deathAnimation = require("src.render.deathAnimation")
local theme = require("src.ui.theme")
local i18n = require("src.core.i18n")

local M = {}

local cos = math.cos
local sin = math.sin
local sqrt = math.sqrt
local atan2 = math.atan2
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor

-- Pre-allocated buffers & compiled gradients for unified Astral Dagger ribbon trails (zero GC)
local MAX_SWORD_TRAIL_PTS = 24
local swordTrailX = {}
local swordTrailY = {}
local swordLeftX = {}
local swordLeftY = {}
local swordRightX = {}
local swordRightY = {}
local swordOptsScratch = {}
local potionOptsScratch = {}

local projTrailMesh = nil
local projTrailVerts = {}
for i = 1, MAX_SWORD_TRAIL_PTS * 2 do
  projTrailVerts[i] = { 0, 0, 0, 0, 1, 1, 1, 1 }
end
local projGlowTex = nil

local function ensureProjGlowTex()
  if projGlowTex then return projGlowTex end
  local sz = 64
  local id = love.image.newImageData(sz, sz)
  local half = sz * 0.5
  id:mapPixel(function(x, y)
    local dx = (x + 0.5 - half) / half
    local dy = (y + 0.5 - half) / half
    local d = sqrt(dx * dx + dy * dy)
    if d >= 1 then return 1, 1, 1, 0 end
    local a = (1 - d) * (1 - d)
    return 1, 1, 1, a
  end)
  projGlowTex = love.graphics.newImage(id)
  projGlowTex:setFilter("linear", "linear")
  id:release()
  return projGlowTex
end

local function drawProjGlow(r, g, b, a, radius)
  local lg = love.graphics
  local tex = ensureProjGlowTex()
  local tx, ty = vg.transformPoint(0, 0)
  local prevSh = lg.getShader()
  if prevSh then lg.setShader() end
  lg.setColor(r, g, b, a * vg.getAlpha())
  local sc = (radius * 2) / 64
  lg.draw(tex, tx, ty, 0, sc, sc, 32, 32)
  if prevSh then lg.setShader(prevSh) end
  lg.setColor(1, 1, 1, 1)
end

local function drawProjRibbonMesh(numPts, r0, g0, b0, a0, r1, g1, b1, a1)
  if numPts < 2 then return end
  local lg = love.graphics
  if not projTrailMesh then
    projTrailMesh = lg.newMesh(MAX_SWORD_TRAIL_PTS * 2, "strip", "stream")
  end
  local denom = max(1, numPts - 1)
  local effA = vg.getAlpha()
  local vCount = 0
  for ti = 1, numPts do
    local t = (ti - 1) / denom
    local r = r0 + (r1 - r0) * t
    local g = g0 + (g1 - g0) * t
    local b = b0 + (b1 - b0) * t
    local a = (a0 + (a1 - a0) * t) * effA
    vCount = vCount + 1
    local vl = projTrailVerts[vCount]
    vl[1], vl[2], vl[5], vl[6], vl[7], vl[8] = swordLeftX[ti], swordLeftY[ti], r, g, b, a
    vCount = vCount + 1
    local vr = projTrailVerts[vCount]
    vr[1], vr[2], vr[5], vr[6], vr[7], vr[8] = swordRightX[ti], swordRightY[ti], r, g, b, a
  end
  projTrailMesh:setVertices(projTrailVerts, 1, vCount)
  projTrailMesh:setDrawRange(1, vCount)
  local prevSh = lg.getShader()
  if prevSh then lg.setShader() end
  lg.setColor(1, 1, 1, 1)
  lg.draw(projTrailMesh)
  if prevSh then lg.setShader(prevSh) end
end

local function drawLocalTaperMesh(xTail, xHead, halfW, r0, g0, b0, a0, r1, g1, b1, a1)
  local lg = love.graphics
  if not projTrailMesh then
    projTrailMesh = lg.newMesh(MAX_SWORD_TRAIL_PTS * 2, "strip", "stream")
  end
  local effA = vg.getAlpha()
  local midX = xTail + (xHead - xTail) * 0.65
  local mr, mg, mb, ma = (r0 + r1) * 0.5, (g0 + g1) * 0.5, (b0 + b1) * 0.5, (a0 + a1) * 0.5 * effA
  local v1, v2, v3, v4, v5, v6 = projTrailVerts[1], projTrailVerts[2], projTrailVerts[3], projTrailVerts[4], projTrailVerts[5], projTrailVerts[6]
  v1[1], v1[2] = vg.transformPoint(xTail, 0); v1[5], v1[6], v1[7], v1[8] = r0, g0, b0, a0 * effA
  v2[1], v2[2] = vg.transformPoint(xTail, 0); v2[5], v2[6], v2[7], v2[8] = r0, g0, b0, a0 * effA
  v3[1], v3[2] = vg.transformPoint(midX, -halfW); v3[5], v3[6], v3[7], v3[8] = mr, mg, mb, ma
  v4[1], v4[2] = vg.transformPoint(midX,  halfW); v4[5], v4[6], v4[7], v4[8] = mr, mg, mb, ma
  v5[1], v5[2] = vg.transformPoint(xHead, 0); v5[5], v5[6], v5[7], v5[8] = r1, g1, b1, a1 * effA
  v6[1], v6[2] = vg.transformPoint(xHead, 0); v6[5], v6[6], v6[7], v6[8] = r1, g1, b1, a1 * effA
  projTrailMesh:setVertices(projTrailVerts, 1, 6)
  projTrailMesh:setDrawRange(1, 6)
  local prevSh = lg.getShader()
  if prevSh then lg.setShader() end
  lg.setColor(1, 1, 1, 1)
  lg.draw(projTrailMesh)
  if prevSh then lg.setShader(prevSh) end
end

local sniperArrowCanvas = nil
local sniperArrowBatch = nil

local function ensureSniperArrowBatch()
  if sniperArrowBatch then return sniperArrowBatch end
  local c = love.graphics.newCanvas(64, 24, { msaa = 0, dpiscale = 2 })
  c:setFilter("linear", "linear")
  local lg = love.graphics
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
  vg.translate(36, 12)
  drawLocalTaperMesh(-26, 8, 2.5, 162 / 255, 155 / 255, 254 / 255, 0.0, 224 / 255, 86 / 255, 253 / 255, 0.78)
  vg.setStrokeColor("#dfe4ea"); vg.setLineWidth(2.0)
  vg.beginPath(); vg.moveTo(-16, 0); vg.lineTo(8, 0); vg.stroke()
  vg.setFillColor("#a29bfe")
  vg.beginPath(); vg.moveTo(-16, 0); vg.lineTo(-22, -4); vg.lineTo(-18, 0); vg.lineTo(-22, 4); vg.closePath(); vg.fill()
  vg.setFillColor("#e056fd"); vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.2)
  vg.beginPath(); vg.moveTo(8, -4); vg.lineTo(16, 0); vg.lineTo(8, 4); vg.lineTo(6, 0); vg.closePath(); vg.fill(); vg.stroke()
  vg.setFillColor("#ffffff"); vg.fillRect(8, -1, 3, 2)
  vg.pop()
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  lg.setShader(prevSh)
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh2) else lg.setScissor() end
  lg.setBlendMode(prevB, prevA)
  lg.setColor(pr, pg, pb, pa)
  sniperArrowCanvas = c
  sniperArrowBatch = lg.newSpriteBatch(sniperArrowCanvas, 128, "stream")
  return sniperArrowBatch
end

local POTION_RIBBON_NORMAL = vg.compileStops({
  { 0.0, "rgba(214, 162, 232, 0.78)" },
  { 0.48, "rgba(155, 89, 182, 0.42)" },
  { 1.0, "rgba(108, 52, 131, 0)" },
})
local POTION_RIBBON_EVOLVED = vg.compileStops({
  { 0.0, "rgba(224, 205, 255, 0.84)" },
  { 0.48, "rgba(162, 155, 254, 0.48)" },
  { 1.0, "rgba(108, 92, 231, 0)" },
})

local SWORD_RIBBON_NORMAL = vg.compileStops({
  { 0.0, "rgba(192, 132, 252, 0.85)" },
  { 0.45, "rgba(124, 58, 237, 0.48)" },
  { 1.0, "rgba(88, 28, 135, 0)" },
})
local SWORD_RIBBON_EVOLVED = vg.compileStops({
  { 0.0, "rgba(254, 240, 138, 0.88)" },
  { 0.45, "rgba(241, 196, 15, 0.52)" },
  { 1.0, "rgba(217, 119, 6, 0)" },
})
local SWORD_RIBBON_SPECTRAL = vg.compileStops({
  { 0.0, "rgba(243, 232, 255, 0.92)" },
  { 0.48, "rgba(56, 189, 248, 0.58)" },
  { 1.0, "rgba(124, 58, 237, 0)" },
})
local PI = math.pi
local TAU = PI * 2
local DASH_FALLING_ROCK = { 5, 5 }
local METEOR_SMOKE_STOPS = vg.compileStops({
  { 0.0, "rgba(255, 214, 112, 0.85)" },
  { 0.35, "rgba(230, 108, 24, 0.55)" },
  { 0.72, "rgba(42, 24, 18, 0.38)" },
  { 1.0, "rgba(18, 12, 10, 0)" },
})
local FISSURE_BED_STOPS = vg.compileStops({
  { 0.0, "rgba(18, 8, 6, 0.52)" },
  { 0.65, "rgba(28, 12, 8, 0.28)" },
  { 1.0, "rgba(18, 8, 6, 0)" },
})
local METEOR_SHADOW_STOPS = vg.compileStops({
  { 0.0, "rgba(12, 6, 4, 0.52)" },
  { 0.58, "rgba(22, 10, 6, 0.28)" },
  { 1.0, "rgba(12, 6, 4, 0)" },
})
local SAND_BOIL_BED_STOPS = vg.compileStops({
  { 0.0, "rgba(29, 15, 6, 0.62)" },
  { 0.55, "rgba(74, 43, 18, 0.36)" },
  { 1.0, "rgba(74, 43, 18, 0)" },
})
local COIL_WIND_WASH_F1 = vg.compileStops({
  { 0.0,  "rgba(168, 122, 66, 0)" },
  { 0.18, "rgba(124, 80, 36, 0.28)" },
  { 0.78, "rgba(92, 56, 24, 0.22)" },
  { 1.0,  "rgba(92, 56, 24, 0)" },
})
local COIL_WIND_WASH_F2 = vg.compileStops({
  { 0.0,  "rgba(46, 32, 40, 0)" },
  { 0.18, "rgba(28, 18, 30, 0.34)" },
  { 0.78, "rgba(20, 28, 24, 0.24)" },
  { 1.0,  "rgba(20, 28, 24, 0)" },
})
local COIL_FISSURE_SEGS = {
  { u0 = 0.12, u1 = 0.26, y0 = -2.0, ym =  5.5, y1 =  1.0 },
  { u0 = 0.30, u1 = 0.45, y0 =  2.5, ym = -7.0, y1 = -1.5 },
  { u0 = 0.49, u1 = 0.64, y0 = -3.0, ym =  6.5, y1 =  3.0 },
  { u0 = 0.68, u1 = 0.81, y0 =  1.5, ym = -6.0, y1 =  0.5 },
  { u0 = 0.85, u1 = 0.96, y0 = -1.0, ym =  4.2, y1 = -1.5 },
}
local COIL_WIND_STREAKS = {
  { yOff = -15, len = 74, phase = 0.05, speed = 0.044, w = 1.8, bow = -3.2 },
  { yOff =   0, len = 96, phase = 0.42, speed = 0.052, w = 2.2, bow =  2.4 },
  { yOff =  14, len = 68, phase = 0.74, speed = 0.040, w = 1.5, bow =  3.6 },
}
local COIL_SAND_GRAINS = {
  { phase = 0.08, speed = 0.046, yOff = -11, r = 1.7, spark = false },
  { phase = 0.24, speed = 0.052, yOff =   7, r = 2.0, spark = true  },
  { phase = 0.41, speed = 0.039, yOff =  -4, r = 1.4, spark = true  },
  { phase = 0.57, speed = 0.048, yOff =  13, r = 1.9, spark = false },
  { phase = 0.71, speed = 0.042, yOff = -15, r = 1.5, spark = true  },
  { phase = 0.84, speed = 0.055, yOff =   2, r = 1.8, spark = false },
  { phase = 0.95, speed = 0.044, yOff =  -8, r = 1.3, spark = false },
}
local SAND_TAIL_SWEEP_STOPS = vg.compileStops({
  { 0.00, "rgba(28, 15, 8, 0.08)" },
  { 0.18, "rgba(28, 15, 8, 0.34)" },
  { 0.62, "rgba(28, 15, 8, 0.50)" },
  { 0.90, "rgba(28, 15, 8, 0.38)" },
  { 1.00, "rgba(28, 15, 8, 0.08)" },
})
local SAND_RING_STOPS = vg.compileStops({
  { 0.00, "rgba(18, 10, 14, 0.05)" },
  { 0.55, "rgba(22, 12, 16, 0.18)" },
  { 0.78, "rgba(18, 10, 12, 0.56)" },
  { 0.92, "rgba(28, 52, 32, 0.44)" },
  { 1.00, "rgba(18, 10, 12, 0.08)" },
})
local LEAP_LAND_FX = {
  veilF1 = vg.compileStops({
    { 0.0, "rgba(196, 150, 84, 0.18)" },
    { 0.58, "rgba(154, 108, 56, 0.08)" },
    { 1.0, "rgba(154, 108, 56, 0)" },
  }),
  veilF2 = vg.compileStops({
    { 0.0, "rgba(64, 48, 54, 0.22)" },
    { 0.58, "rgba(38, 58, 42, 0.10)" },
    { 1.0, "rgba(28, 22, 28, 0)" },
  }),
  arcs = {
    { a0 = 0.14, a1 = 1.24, rMul = 0.99, jit =  0.032, phase = 0.0 },
    { a0 = 1.68, a1 = 2.86, rMul = 1.02, jit = -0.028, phase = 1.7 },
    { a0 = 3.30, a1 = 4.46, rMul = 0.98, jit =  0.030, phase = 3.1 },
    { a0 = 4.92, a1 = 5.96, rMul = 1.01, jit = -0.026, phase = 4.8 },
  },
  grains = {
    { a = 0.26, rF = 0.88, rate = 0.046, phase = 0.05, h = 11, sz = 2.1, lit = true  },
    { a = 0.74, rF = 0.96, rate = 0.039, phase = 0.31, h = 14, sz = 1.8, lit = false },
    { a = 1.32, rF = 0.82, rate = 0.051, phase = 0.62, h = 10, sz = 2.3, lit = true  },
    { a = 1.88, rF = 0.94, rate = 0.043, phase = 0.17, h = 13, sz = 1.6, lit = false },
    { a = 2.41, rF = 0.78, rate = 0.048, phase = 0.48, h = 12, sz = 2.0, lit = true  },
    { a = 2.95, rF = 0.98, rate = 0.041, phase = 0.79, h =  9, sz = 1.7, lit = false },
    { a = 3.48, rF = 0.86, rate = 0.053, phase = 0.24, h = 15, sz = 2.2, lit = true  },
    { a = 4.02, rF = 0.93, rate = 0.037, phase = 0.56, h = 11, sz = 1.9, lit = false },
    { a = 4.58, rF = 0.74, rate = 0.045, phase = 0.88, h = 13, sz = 2.0, lit = true  },
    { a = 5.14, rF = 0.95, rate = 0.050, phase = 0.12, h = 10, sz = 1.6, lit = false },
    { a = 5.64, rF = 0.84, rate = 0.042, phase = 0.41, h = 12, sz = 2.2, lit = true  },
    { a = 6.08, rF = 0.91, rate = 0.047, phase = 0.73, h = 11, sz = 1.8, lit = false },
  },
}
local APOPHIS_BILE_FX = {
  seepStops = vg.compileStops({
    { 0.0,  "rgba(18, 12, 8, 0.48)" },
    { 0.58, "rgba(34, 24, 15, 0.24)" },
    { 1.0,  "rgba(34, 24, 15, 0)" },
  }),
  bodyStops = vg.compileStops({
    { 0.0,  "#061d0d" },
    { 0.42, "#0a3216" },
    { 0.80, "#115422" },
    { 1.0,  "#06180a" },
  }),
  lobes = {
    { ang = 0.24, dist = 0.36, rx = 0.62, ry = 0.46, rot =  0.22 },
    { ang = 1.92, dist = 0.30, rx = 0.56, ry = 0.40, rot = -0.35 },
    { ang = 3.28, dist = 0.40, rx = 0.60, ry = 0.44, rot =  0.18 },
    { ang = 4.90, dist = 0.28, rx = 0.52, ry = 0.38, rot = -0.24 },
  },
  bubbles = {
    { ang = 0.58, dist = 0.26, rate = 0.036, phase = 0.12, rMin = 1.1, rAmp = 0.9 },
    { ang = 2.24, dist = 0.44, rate = 0.044, phase = 0.41, rMin = 1.3, rAmp = 1.0 },
    { ang = 3.82, dist = 0.32, rate = 0.032, phase = 0.72, rMin = 1.0, rAmp = 0.8 },
    { ang = 5.36, dist = 0.50, rate = 0.048, phase = 0.88, rMin = 1.2, rAmp = 0.9 },
  },
  droplets = {
    { ang = 0.65, dist = 1.18, r = 2.9 },
    { ang = 2.94, dist = 1.24, r = 2.2 },
    { ang = 4.78, dist = 1.16, r = 2.5 },
  },
  monolithLava = {
    scorchStops = vg.compileStops({
      { 0.0,  "rgba(18, 8, 12, 0.54)" },
      { 0.58, "rgba(42, 16, 14, 0.28)" },
      { 1.0,  "rgba(42, 16, 14, 0)" },
    }),
    bodyStops = vg.compileStops({
      { 0.0,  "#ffbe55" },
      { 0.34, "#e85d16" },
      { 0.72, "#7a1a12" },
      { 1.0,  "#241016" },
    }),
    lobes = {
      { ang = 0.30, dist = 0.36, rx = 0.62, ry = 0.45, rot =  0.20 },
      { ang = 1.98, dist = 0.32, rx = 0.56, ry = 0.40, rot = -0.32 },
      { ang = 3.36, dist = 0.40, rx = 0.60, ry = 0.44, rot =  0.16 },
      { ang = 5.02, dist = 0.28, rx = 0.50, ry = 0.38, rot = -0.22 },
    },
    bubbles = {
      { ang = 0.72, dist = 0.30, rate = 0.036, phase = 0.14, rMin = 1.4, rAmp = 1.1 },
      { ang = 2.48, dist = 0.46, rate = 0.044, phase = 0.48, rMin = 1.2, rAmp = 1.0 },
      { ang = 4.22, dist = 0.34, rate = 0.032, phase = 0.79, rMin = 1.3, rAmp = 0.9 },
    },
    crustChips = {
      { ang = 0.58, dist = 0.88, rx = 4.6, ry = 2.7, rot =  0.35 },
      { ang = 2.78, dist = 0.94, rx = 4.0, ry = 2.4, rot = -0.42 },
      { ang = 4.62, dist = 0.86, rx = 3.8, ry = 2.2, rot =  0.24 },
    },
    droplets = {
      { ang = 0.92, dist = 1.18, r = 2.8 },
      { ang = 3.12, dist = 1.22, r = 2.2 },
      { ang = 5.18, dist = 1.15, r = 2.5 },
    },
  },
  monolithProj = {
    orbHaloStops = vg.compileStops({
      { 0.0,  "rgba(255, 224, 140, 0.72)" },
      { 0.42, "rgba(255, 118, 32, 0.42)" },
      { 1.0,  "rgba(120, 22, 12, 0)" },
    }),
    orbTailStops = vg.compileStops({
      { 0.0,  "rgba(255, 118, 32, 0)" },
      { 0.55, "rgba(232, 93, 22, 0.45)" },
      { 1.0,  "rgba(255, 210, 114, 0.85)" },
    }),
    meteorSmokeStops = METEOR_SMOKE_STOPS,
  },
}
local APOPHIS_BILE_HALO_STOPS = vg.compileStops({
  { 0.0,  "rgba(200, 255, 203, 0.78)" },
  { 0.35, "rgba(68, 240, 92, 0.44)" },
  { 0.72, "rgba(18, 133, 42, 0.20)" },
  { 1.0,  "rgba(18, 133, 42, 0)" },
})
local QUICKSAND_FUNNEL_STOPS = vg.compileStops({
  { 0.0, "rgba(12, 6, 3, 0.88)" },
  { 0.22, "rgba(38, 19, 8, 0.72)" },
  { 0.56, "rgba(110, 71, 36, 0.44)" },
  { 0.84, "rgba(189, 141, 79, 0.16)" },
  { 1.0, "rgba(189, 141, 79, 0)" },
})
local CATACLYSM_STORM_STOPS = vg.compileStops({
  { 0.00, "rgba(140, 97, 53, 0)" },
  { 0.29, "rgba(140, 97, 53, 0)" },
  { 0.34, "rgba(140, 97, 53, 0.06)" },
  { 0.37, "rgba(168, 122, 66, 0.34)" },
  { 0.43, "rgba(54, 29, 13, 0.64)" },
  { 0.61, "rgba(34, 18, 8, 0.78)" },
  { 1.00, "rgba(22, 11, 5, 0.86)" },
})
local CATACLYSM_GUST_COS = cos(-0.26)
local CATACLYSM_GUST_SIN = sin(-0.26)
local CATACLYSM_GUSTS = {
  { lane = -0.84, speed = 0.029, phase = 0.04, len = 148, thick = 2.4, emerald = false, alpha = 0.26 },
  { lane = -0.68, speed = 0.036, phase = 0.51, len = 118, thick = 1.6, emerald = true,  alpha = 0.24 },
  { lane = -0.54, speed = 0.025, phase = 0.23, len = 172, thick = 2.6, emerald = false, alpha = 0.30 },
  { lane = -0.40, speed = 0.033, phase = 0.78, len = 132, thick = 1.8, emerald = false, alpha = 0.22 },
  { lane = -0.26, speed = 0.040, phase = 0.14, len = 112, thick = 1.5, emerald = false, alpha = 0.20 },
  { lane = -0.12, speed = 0.027, phase = 0.63, len = 164, thick = 2.2, emerald = false, alpha = 0.28 },
  { lane =  0.02, speed = 0.035, phase = 0.37, len = 128, thick = 1.6, emerald = true,  alpha = 0.22 },
  { lane =  0.16, speed = 0.026, phase = 0.86, len = 168, thick = 2.5, emerald = false, alpha = 0.32 },
  { lane =  0.30, speed = 0.038, phase = 0.19, len = 120, thick = 1.7, emerald = false, alpha = 0.24 },
  { lane =  0.44, speed = 0.031, phase = 0.68, len = 152, thick = 2.3, emerald = false, alpha = 0.28 },
  { lane =  0.58, speed = 0.042, phase = 0.09, len = 116, thick = 1.5, emerald = true,  alpha = 0.25 },
  { lane =  0.72, speed = 0.028, phase = 0.46, len = 160, thick = 2.6, emerald = false, alpha = 0.34 },
  { lane =  0.84, speed = 0.034, phase = 0.91, len = 136, thick = 1.9, emerald = false, alpha = 0.22 },
  { lane = -0.04, speed = 0.032, phase = 0.56, len = 142, thick = 1.8, emerald = false, alpha = 0.19 },
}
local BOLT_X = { 0, 0, 0, 0, 0, 0 }
local BOLT_Y = { 0, 0, 0, 0, 0, 0 }
local DASH_SAND_RING = { 7, 5 }
local DASH_QUICKSAND_RING = { 10, 7 }

local heatGlowCanvas = nil
local magmaGradCache = {}
local magmaStops = vg.compileStops({
  { 0.0, "#ffffff" },
  { 0.2, "#fff176" },
  { 0.5, "#f39c12" },
  { 0.78, "#d35400" },
  { 1.0, "rgba(44, 20, 15, 0.85)" }
})

-- Pre-compiled gradients for SOUL_SCYTHE & 22 enemyBullet archetypes (zero per-frame alloc)
local REAPER_ORB_CYAN_TRAIL = vg.compileStops({
  { 0.0, "rgba(0, 206, 201, 0)" },
  { 0.4, "rgba(0, 206, 201, 0.28)" },
  { 0.75, "rgba(0, 206, 201, 0.65)" },
  { 1.0, "rgba(255, 255, 255, 0.9)" },
})
local REAPER_ORB_RED_TRAIL = vg.compileStops({
  { 0.0, "rgba(255, 71, 87, 0)" },
  { 0.4, "rgba(255, 71, 87, 0.28)" },
  { 0.75, "rgba(255, 71, 87, 0.65)" },
  { 1.0, "rgba(255, 255, 255, 0.9)" },
})
local REAPER_ORB_CYAN_HALO = vg.compileStops({
  { 0.0, "rgba(0, 206, 201, 0.85)" },
  { 0.45, "rgba(0, 206, 201, 0.45)" },
  { 1.0, "rgba(0, 206, 201, 0)" },
})
local REAPER_ORB_RED_HALO = vg.compileStops({
  { 0.0, "rgba(255, 71, 87, 0.85)" },
  { 0.45, "rgba(255, 71, 87, 0.45)" },
  { 1.0, "rgba(255, 71, 87, 0)" },
})
local ASTRAL_CYAN_TRAIL = vg.compileStops({
  { 0.0, "rgba(0, 206, 201, 0)" },
  { 0.5, "rgba(0, 206, 201, 0.4)" },
  { 1.0, "rgba(255, 255, 255, 0.9)" },
})
local ASTRAL_RED_TRAIL = vg.compileStops({
  { 0.0, "rgba(255, 71, 87, 0)" },
  { 0.5, "rgba(255, 71, 87, 0.4)" },
  { 1.0, "rgba(255, 255, 255, 0.9)" },
})
local BASALT_LANCE_TAIL = vg.compileStops({
  { 0.0,  "rgba(255, 148, 54, 0)" },
  { 0.52, "rgba(232, 93, 22, 0.55)" },
  { 1.0,  "#ffd272" },
})
local ABYSSAL_BOLT_GRAD = vg.compileStops({
  { 0.0, "rgba(142, 68, 173, 0)" },
  { 0.4, "rgba(142, 68, 173, 0.55)" },
  { 0.8, "rgba(0, 206, 201, 0.85)" },
  { 1.0, "#ffffff" },
})
local VAMPIRE_BAT_TAIL = vg.compileStops({
  { 0.0, "rgba(40, 2, 8, 0)" },
  { 0.6, "rgba(142, 68, 173, 0.4)" },
  { 1.0, "rgba(255, 23, 68, 0.7)" },
})
local BLOOD_ORB_HALO = vg.compileStops({
  { 0.0, "rgba(255, 0, 85, 0.9)" },
  { 0.4, "rgba(200, 15, 45, 0.6)" },
  { 0.8, "rgba(80, 5, 20, 0.3)" },
  { 1.0, "rgba(0, 0, 0, 0)" },
})
local BLOOD_CLAW_TRAIL = vg.compileStops({
  { 0.0, "rgba(255, 23, 68, 0)" },
  { 0.5, "rgba(180, 10, 35, 0.65)" },
  { 1.0, "rgba(255, 255, 255, 0.95)" },
})
local SNIPER_ARROW_TRAIL = vg.compileStops({
  { 0.0, "rgba(156, 136, 255, 0)" },
  { 0.5, "rgba(162, 155, 254, 0.45)" },
  { 1.0, "rgba(224, 86, 253, 0.9)" },
})
local SCYTHE_WHIRL_CYAN = vg.compileStops({
  { 0.0, "rgba(0, 0, 0, 0)" },
  { 0.65, "rgba(0, 206, 201, 0.20)" },
  { 1.0, "rgba(0, 0, 0, 0)" },
})
local SCYTHE_WHIRL_RED = vg.compileStops({
  { 0.0, "rgba(0, 0, 0, 0)" },
  { 0.65, "rgba(255, 71, 87, 0.24)" },
  { 1.0, "rgba(0, 0, 0, 0)" },
})
local SCYTHE_BLADE_STEEL = vg.compileStops({
  { 0.0, "#74b9ff" },
  { 0.4, "#c7ecee" },
  { 0.8, "#dff9fb" },
  { 1.0, "#ffffff" },
})

local CHAOS_HALO_STOPS = vg.compileStops({
  { 0.0, "rgba(255, 71, 87, 0.88)" },
  { 0.48, "rgba(155, 89, 182, 0.48)" },
  { 1.0, "rgba(142, 68, 173, 0)" },
})
local CHAOS_TAIL_STOPS = vg.compileStops({
  { 0.0, "rgba(142, 68, 173, 0)" },
  { 0.55, "rgba(231, 76, 60, 0.52)" },
  { 1.0, "rgba(255, 118, 117, 0.90)" },
})
local FIRE_SMOKE_TAIL_STOPS = vg.compileStops({
  { 0.0, "rgba(35, 30, 32, 0)" },
  { 0.55, "rgba(42, 34, 34, 0.48)" },
  { 0.82, "rgba(230, 126, 34, 0.58)" },
  { 1.0, "rgba(255, 224, 130, 0.88)" },
})
local CHITIN_TAIL_STOPS = vg.compileStops({
  { 0.0, "rgba(142, 68, 173, 0)" },
  { 0.55, "rgba(0, 206, 201, 0.36)" },
  { 1.0, "rgba(224, 86, 253, 0.82)" },
})
local BELL_TAIL_STOPS = vg.compileStops({
  { 0.0, "rgba(255, 213, 79, 0)" },
  { 0.60, "rgba(255, 193, 7, 0.30)" },
  { 1.0, "rgba(255, 246, 204, 0.72)" },
})
local MIRROR_TAIL_STOPS = vg.compileStops({
  { 0.0, "rgba(162, 155, 254, 0)" },
  { 0.52, "rgba(139, 231, 255, 0.45)" },
  { 1.0, "rgba(237, 250, 255, 0.90)" },
})
local MAGMA_HALO_STOPS = vg.compileStops({
  { 0.0, "rgba(255, 224, 130, 0.85)" },
  { 0.42, "rgba(230, 126, 34, 0.45)" },
  { 0.82, "rgba(192, 57, 43, 0.14)" },
  { 1.0, "rgba(192, 57, 43, 0)" },
})
local MAGMA_TAIL_STOPS = vg.compileStops({
  { 0.0, "rgba(192, 57, 43, 0)" },
  { 0.45, "rgba(211, 84, 0, 0.52)" },
  { 0.82, "rgba(243, 156, 18, 0.86)" },
  { 1.0, "rgba(255, 241, 118, 0.95)" },
})
local COSMIC_TAIL_STOPS = vg.compileStops({
  { 0.0, "rgba(142, 68, 173, 0)" },
  { 0.38, "rgba(232, 67, 147, 0.55)" },
  { 0.78, "rgba(0, 206, 201, 0.88)" },
  { 1.0, "rgba(255, 255, 255, 0.98)" },
})
local COSMIC_HALO_STOPS = vg.compileStops({
  { 0.0, "rgba(129, 236, 236, 0.82)" },
  { 0.42, "rgba(232, 67, 147, 0.45)" },
  { 1.0, "rgba(142, 68, 173, 0)" },
})
local QUANTUM_TAIL_STOPS = vg.compileStops({
  { 0.0, "rgba(108, 92, 231, 0)" },
  { 0.48, "rgba(0, 206, 201, 0.45)" },
  { 0.85, "rgba(129, 236, 236, 0.85)" },
  { 1.0, "rgba(255, 255, 255, 0.95)" },
})

local hexCache = {}
local function hexToRgb(hex)
  if type(hex) ~= "string" then return 1, 0.3, 0.3 end
  local cached = hexCache[hex]
  if cached then return cached[1], cached[2], cached[3] end
  local h = hex:gsub("#", "")
  local r, g, b = 1, 0.3, 0.3
  if #h == 6 then
    local rn = tonumber(h:sub(1, 2), 16)
    local gn = tonumber(h:sub(3, 4), 16)
    local bn = tonumber(h:sub(5, 6), 16)
    if rn and gn and bn then
      r, g, b = rn / 255, gn / 255, bn / 255
    end
  end
  hexCache[hex] = { r, g, b }
  return r, g, b
end

local scratchLinGrad = {
  type = 1, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 0,
  stopCount = 0, stops = nil, colors = nil, stopsId = 0,
}
local scratchRadGrad = {
  type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
  stopCount = 0, stops = nil, colors = nil, stopsId = 0,
}

local function useLinGrad(x0, y0, x1, y1, compiled)
  scratchLinGrad.x0, scratchLinGrad.y0 = x0, y0
  scratchLinGrad.x1, scratchLinGrad.y1 = x1, y1
  scratchLinGrad.stopCount = compiled.stopCount
  scratchLinGrad.stops = compiled.stops
  scratchLinGrad.colors = compiled.colors
  scratchLinGrad.stopsId = compiled.stopsId
  vg.setFillGradient(scratchLinGrad)
end

local function useRadGrad(x0, y0, r0, x1, y1, r1, compiled)
  scratchRadGrad.x0, scratchRadGrad.y0 = x0, y0
  scratchRadGrad.r0 = max(0, r0 or 0)
  scratchRadGrad.x1, scratchRadGrad.y1 = x1, y1
  scratchRadGrad.r1 = max(0.001, r1 or 0.001)
  scratchRadGrad.stopCount = compiled.stopCount
  scratchRadGrad.stops = compiled.stops
  scratchRadGrad.colors = compiled.colors
  scratchRadGrad.stopsId = compiled.stopsId
  vg.setFillGradient(scratchRadGrad)
end

local colorPalettes = {}
local function getColorPalette(hex, fallbackHex)
  local raw = (type(hex) == "string" and #hex >= 6) and hex or fallbackHex
  local key = raw:lower()
  local cached = colorPalettes[key]
  if cached then return cached end
  local r, g, b = hexToRgb(key)
  local lr = r + (1 - r) * 0.48
  local lg = g + (1 - g) * 0.48
  local lb = b + (1 - b) * 0.48
  local dr, dg, db = r * 0.14, g * 0.14, b * 0.14
  local pal = {
    r = r, g = g, b = b,
    lr = lr, lg = lg, lb = lb,
    dr = dr, dg = dg, db = db,
    halo = vg.compileStops({
      { 0.0,  { r, g, b, 0.78 } },
      { 0.48, { r, g, b, 0.32 } },
      { 1.0,  { r, g, b, 0.0 } },
    }),
    tail = vg.compileStops({
      { 0.0,  { r, g, b, 0.0 } },
      { 0.58, { r, g, b, 0.48 } },
      { 1.0,  { lr, lg, lb, 0.92 } },
    }),
    plasmaTail = vg.compileStops({
      { 0.0,  { r, g, b, 0.0 } },
      { 0.42, { r, g, b, 0.34 } },
      { 0.82, { r, g, b, 0.78 } },
      { 1.0,  { 1.0, 1.0, 1.0, 0.95 } },
    }),
  }
  colorPalettes[key] = pal
  return pal
end

local function drawAbyssalBoltLocal(angle, radius)
  local r = radius or 5.5
  local scale = r / 5.5
  vg.push()
  vg.rotate(angle or 0)
  vg.scale(scale, scale)

  vg.setFillGradient(vg.linearGradientCompiled(-16, 0, 8, 0, ABYSSAL_BOLT_GRAD))
  vg.beginPath()
  vg.moveTo(-16, 0)
  vg.lineTo(4, -3.5)
  vg.lineTo(10, 0)
  vg.lineTo(4, 3.5)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)

  vg.setFillColor("#ffffff")
  vg.fillCircle(4, 0, 2, 10)
  vg.pop()
end

local function strokeCleanCircle(cx, cy, r, segs)
  if not r or r <= 0.05 then return end
  local n = segs or 20
  local step = TAU / n
  vg.beginPath()
  for i = 0, n - 1 do
    local a = i * step
    local px, py = cx + cos(a) * r, cy + sin(a) * r
    if i == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
  vg.closePath()
  vg.stroke()
end

local function strokeCleanEllipse(cx, cy, rx, ry, segs)
  if not rx or not ry or rx <= 0.05 or ry <= 0.05 then return end
  local n = segs or 28
  local step = TAU / n
  vg.beginPath()
  for i = 0, n - 1 do
    local a = i * step
    local px, py = cx + cos(a) * rx, cy + sin(a) * ry
    if i == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
  vg.closePath()
  vg.stroke()
end

local function drawMagmaOrbLocal(r, ang, fc, xSeed, simpleEffects)
  local pulse = 1.0 + sin(fc * 0.22 + (xSeed or 0) * 0.04) * 0.09
  -- Tapered magma ember tail aligned to travel direction
  vg.push()
  vg.rotate(ang or 0)
  useLinGrad(-r * 2.7, 0, r * 0.5, 0, MAGMA_TAIL_STOPS)
  vg.beginPath()
  vg.moveTo(-r * 2.7, 0)
  vg.quadraticCurveTo(-r * 1.15, -r * 0.92, r * 0.5, -r * 0.42)
  vg.lineTo(r * 0.5, r * 0.42)
  vg.quadraticCurveTo(-r * 1.15, r * 0.92, -r * 2.7, 0)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)
  vg.pop()
  -- Soft solar-orange radial corona (skipped in Low mode)
  if not simpleEffects then
    useRadGrad(0, 0, r * 0.15, 0, 0, r * 2.05 * pulse, MAGMA_HALO_STOPS)
    vg.fillCircle(0, 0, r * 2.05 * pulse, 20)
    vg.setFillGradient(nil)
  end
  -- Obsidian-basalt body with seamless gothic ink outline and subtle molten rim
  vg.setFillColor("#24140f")
  vg.fillCircle(0, 0, r * 0.94, 20)
  vg.setStrokeColor("#0c101a")
  vg.setLineWidth(max(1.8, min(3.0, r * 0.26)))
  strokeCleanCircle(0, 0, r * 0.94, 22)
  vg.setStrokeColor("#e67e22")
  vg.setLineWidth(max(1.0, min(1.7, r * 0.14)))
  strokeCleanCircle(0, 0, r * 0.85, 22)
  -- Irregular branching volcanic fissures connecting smoothly to the molten rim
  vg.push()
  vg.rotate(fc * 0.08 + (xSeed or 0) * 0.03)
  vg.setLineJoin("round")
  vg.setLineCap("butt")
  vg.setStrokeColor("#f39c12")
  vg.setLineWidth(max(1.0, min(1.75, r * 0.13)))
  vg.beginPath()
  vg.moveTo(-r * 0.04, 0); vg.lineTo(-r * 0.28, -r * 0.36); vg.lineTo(-r * 0.12, -r * 0.84)
  vg.moveTo(-r * 0.28, -r * 0.36); vg.lineTo(-r * 0.72, -r * 0.44)
  vg.moveTo(r * 0.06, 0.02); vg.lineTo(r * 0.44, -r * 0.14); vg.lineTo(r * 0.82, -r * 0.18)
  vg.moveTo(r * 0.04, r * 0.05); vg.lineTo(r * 0.24, r * 0.48); vg.lineTo(r * 0.32, r * 0.78)
  vg.moveTo(-r * 0.06, r * 0.08); vg.lineTo(-r * 0.46, r * 0.34); vg.lineTo(-r * 0.70, r * 0.48)
  vg.stroke()
  vg.setStrokeColor("#fff176")
  vg.setLineWidth(max(0.55, min(0.95, r * 0.07)))
  vg.beginPath()
  vg.moveTo(-r * 0.04, 0); vg.lineTo(-r * 0.28, -r * 0.36); vg.lineTo(-r * 0.14, -r * 0.78)
  vg.moveTo(r * 0.06, 0.02); vg.lineTo(r * 0.44, -r * 0.14); vg.lineTo(r * 0.76, -r * 0.17)
  vg.moveTo(r * 0.04, r * 0.05); vg.lineTo(r * 0.24, r * 0.48); vg.lineTo(r * 0.30, r * 0.72)
  vg.moveTo(-r * 0.06, r * 0.08); vg.lineTo(-r * 0.46, r * 0.34); vg.lineTo(-r * 0.64, r * 0.44)
  vg.stroke()
  vg.pop()
  -- Molten heart core
  vg.setFillColor("#fff6cc")
  vg.fillCircle(0, 0, max(1.4, r * 0.24), 10)
  -- Orbiting ember sparks (skipped in Low mode)
  if not simpleEffects then
    local ea = fc * 0.12 + (xSeed or 0) * 0.05
    local ed = r * 1.32
    local es = max(1.8, min(3.8, r * 0.28))
    for k = 0, 1 do
      local ka = ea + k * PI
      local kx = cos(ka) * ed
      local ky = sin(ka) * ed
      vg.setFillColor(k == 0 and "#ffbe76" or "#ff793f")
      vg.beginPath()
      vg.moveTo(kx, ky - es)
      vg.lineTo(kx + es * 0.72, ky)
      vg.lineTo(kx, ky + es)
      vg.lineTo(kx - es * 0.72, ky)
      vg.closePath()
      vg.fill()
    end
  end
end

function M.drawAbyssalBolt(angle, radius)
  drawAbyssalBoltLocal(angle, radius)
end

-- 1:1 port of src/render/entities/hazardsRenderer.js:835-1047 (SOUL_SCYTHE)
local G_BLACK_MIST_SOFT = vg.compileStops({
  { 0.0, "rgba(6, 2, 10, 0.40)" },
  { 0.55, "rgba(14, 3, 16, 0.18)" },
  { 1.0, "rgba(6, 2, 10, 0)" },
})
local G_MIST_DASH_STREAM = vg.compileStops({
  { 0.0, "rgba(8, 2, 12, 0)" },
  { 0.25, "rgba(10, 2, 14, 0.34)" },
  { 0.72, "rgba(95, 8, 28, 0.30)" },
  { 1.0, "rgba(8, 2, 12, 0)" },
})
local G_MIST_DASH_SURGE = vg.compileStops({
  { 0.0, "rgba(14, 3, 18, 0)" },
  { 0.65, "rgba(130, 12, 34, 0.42)" },
  { 1.0, "rgba(255, 23, 68, 0.55)" },
})

local G_MIST_DASH_TIP = vg.compileStops({
  { 0.0, "rgba(255, 23, 68, 0.44)" },
  { 0.45, "rgba(110, 10, 30, 0.26)" },
  { 1.0, "rgba(10, 2, 12, 0)" },
})
local function drawSmallBlackBat(bx, by, scale, flap, headingAng, alpha)
  if alpha <= 0.01 then return end
  vg.push()
  vg.translate(bx, by)
  vg.rotate(headingAng or 0)
  vg.scale(scale, scale)
  vg.mulAlpha(alpha)
  vg.setFillColor("#09020b")
  vg.beginPath()
  vg.moveTo(6.5, 0)
  vg.lineTo(1.5, -2.5)
  vg.lineTo(-2.5, -10.5 + flap)
  vg.lineTo(-5.0, -5.0 + flap * 0.45)
  vg.lineTo(-4.0, -2.0)
  vg.lineTo(-6.8, 0)
  vg.lineTo(-4.0, 2.0)
  vg.lineTo(-5.0, 5.0 - flap * 0.45)
  vg.lineTo(-2.5, 10.5 - flap)
  vg.lineTo(1.5, 2.5)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#2d0814")
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(1.5, -2.0); vg.lineTo(-2.5, -9.5 + flap)
  vg.moveTo(1.5, 2.0); vg.lineTo(-2.5, 9.5 - flap)
  vg.stroke()
  vg.setFillColor("#ff1744")
  vg.fillRect(3.0, -1.6, 1.3, 1.2)
  vg.fillRect(3.0, 0.5, 1.3, 1.2)
  vg.pop()
end

local function hashUnit(n)
  local s = sin(n * 12.9898 + 78.233) * 43758.5453
  return s - floor(s)
end

local function drawSoulScythe(bp, t, projAlpha)
  local isRet = bp.isReturning == true
  local r = bp.radius or 20
  local tealCol = isRet and "#ff4757" or "#00cec9"
  local rubyCol = isRet and "#ff4757" or "#c0392b"

  vg.push()
  vg.setAlpha(projAlpha)
  vg.translate(bp.x, bp.y)
  vg.rotate(bp.angle or t)

  -- 1. Motion-blur whirl halo
  vg.setFillGradient(vg.radialGradientCompiled(0, 0, r * 0.3, 0, 0, r * 1.45, isRet and SCYTHE_WHIRL_RED or SCYTHE_WHIRL_CYAN))
  vg.fillCircle(0, 0, r * 1.45, 28)
  vg.setFillGradient(nil)

  if isRet then
    vg.setStrokeColor("rgba(255, 71, 87, 0.6)")
    vg.setLineWidth(2.4)
    vg.setLineDash({ 6, 6 })
    vg.strokeCircle(0, 0, r * 1.35, 28)
    vg.setLineDash(nil)
  end

  -- 2. Shaft, teal collars, serrated crank & pommel orb
  vg.setFillColor("#141a1f")
  vg.fillRect(-1.5, -r * 0.95, 3, r * 1.75)

  vg.setStrokeColor(tealCol)
  vg.setLineWidth(0.9)
  vg.strokeRect(-2.8, -r * 0.45, 5.6, 3)
  vg.strokeRect(-2.8, r * 0.25, 5.6, 3)

  vg.setStrokeColor(tealCol)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(0, r * 0.8)
  vg.lineTo(-r * 0.25, r * 1.0)
  vg.lineTo(-r * 0.25, r * 1.35)
  vg.lineTo(-r * 0.45, r * 1.45)
  vg.stroke()

  vg.setFillColor("#222d36")
  for s = 0, 2 do
    local sy = r * (1.05 + s * 0.1)
    vg.beginPath()
    vg.moveTo(-r * 0.25, sy)
    vg.lineTo(-r * 0.08, sy + r * 0.04)
    vg.lineTo(-r * 0.25, sy + r * 0.08)
    vg.closePath()
    vg.fill()
    vg.stroke()
  end

  vg.setFillColor(tealCol)
  vg.fillCircle(-r * 0.45, r * 1.45, 2.5, 10)

  -- Blade & rear counter-claw at 50% scale anchored near socket
  vg.push()
  vg.translate(0, -r * 0.95)
  vg.scale(0.5, 0.5)
  vg.translate(0, r * 0.95)

  -- 3. Rear counter-claw with ruby inlay
  vg.setFillColor("#1e2b36")
  vg.beginPath()
  vg.moveTo(r * 0.1, -r * 1.0)
  vg.bezierCurveTo(r * 0.35, -r * 1.1, r * 0.55, -r * 0.88, r * 0.65, -r * 0.35)
  vg.bezierCurveTo(r * 0.48, -r * 0.55, r * 0.28, -r * 0.75, r * 0.1, -r * 0.86)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(tealCol)
  vg.setLineWidth(1.8)
  vg.stroke()

  vg.setFillColor(rubyCol)
  vg.beginPath()
  vg.moveTo(r * 0.18, -r * 0.95)
  vg.lineTo(r * 0.36, -r * 1.0)
  vg.lineTo(r * 0.52, -r * 0.80)
  vg.lineTo(r * 0.32, -r * 0.82)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(1.8)
  vg.beginPath()
  vg.moveTo(r * 0.65, -r * 0.35)
  vg.bezierCurveTo(r * 0.48, -r * 0.55, r * 0.28, -r * 0.75, r * 0.1, -r * 0.86)
  vg.stroke()

  -- 4A. Crystal stalactites under junction
  vg.setFillColor(rubyCol)
  vg.beginPath()
  vg.moveTo(-r * 0.35, -r * 0.74); vg.lineTo(-r * 0.42, -r * 0.46); vg.lineTo(-r * 0.48, -r * 0.74)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(-r * 0.48, -r * 0.74); vg.lineTo(-r * 0.53, -r * 0.58); vg.lineTo(-r * 0.58, -r * 0.74)
  vg.closePath(); vg.fill()

  -- 4B. Monumental blade body with domed crest & 3 dorsal spikes
  vg.setFillColor("#1e2b36")
  vg.beginPath()
  vg.moveTo(-r * 0.1, -r * 1.0)
  vg.quadraticCurveTo(-r * 0.2, -r * 1.16, -r * 0.32, -r * 1.24)
  vg.quadraticCurveTo(-r * 0.42, -r * 1.20, -r * 0.5, -r * 1.14)
  vg.quadraticCurveTo(-r * 0.54, -r * 1.25, -r * 0.58, -r * 1.26)
  vg.lineTo(-r * 0.64, -r * 1.16)
  vg.lineTo(-r * 0.7, -r * 1.12)
  vg.quadraticCurveTo(-r * 0.74, -r * 1.22, -r * 0.8, -r * 1.22)
  vg.lineTo(-r * 0.86, -r * 1.12)
  vg.lineTo(-r * 0.92, -r * 1.06)
  vg.quadraticCurveTo(-r * 0.96, -r * 1.14, -r * 1.02, -r * 1.14)
  vg.lineTo(-r * 1.08, -r * 1.04)
  vg.lineTo(-r * 1.15, -r * 0.96)
  vg.bezierCurveTo(-r * 1.45, -r * 0.86, -r * 1.72, -r * 0.55, -r * 1.86, -r * 0.14)
  vg.bezierCurveTo(-r * 1.96, r * 0.20, -r * 1.94, r * 0.44, -r * 1.86, r * 0.58)
  vg.bezierCurveTo(-r * 1.82, r * 0.36, -r * 1.74, r * 0.14, -r * 1.64, -r * 0.08)
  vg.bezierCurveTo(-r * 1.48, -r * 0.38, -r * 1.18, -r * 0.62, -r * 0.6, -r * 0.74)
  vg.lineTo(-r * 0.25, -r * 0.70)
  vg.lineTo(-r * 0.16, -r * 0.60)
  vg.lineTo(-r * 0.1, -r * 0.86)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#0e1419")
  vg.setLineWidth(2.4)
  vg.stroke()

  -- 4C. Faceted ruby channel
  vg.setFillColor(rubyCol)
  vg.beginPath()
  vg.moveTo(-r * 0.25, -r * 0.95)
  vg.lineTo(-r * 0.65, -r * 0.95)
  vg.lineTo(-r * 1.15, -r * 0.78)
  vg.lineTo(-r * 1.55, -r * 0.40)
  vg.lineTo(-r * 1.78, r * 0.15)
  vg.lineTo(-r * 1.70, r * 0.25)
  vg.lineTo(-r * 1.50, -r * 0.20)
  vg.lineTo(-r * 1.10, -r * 0.52)
  vg.lineTo(-r * 0.60, -r * 0.74)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(isRet and "#ff7675" or "#ff4d61")
  vg.setLineWidth(1.4)
  vg.beginPath()
  vg.moveTo(-r * 0.65, -r * 0.95); vg.lineTo(-r * 0.60, -r * 0.74)
  vg.moveTo(-r * 1.15, -r * 0.78); vg.lineTo(-r * 1.10, -r * 0.52)
  vg.moveTo(-r * 1.55, -r * 0.40); vg.lineTo(-r * 1.50, -r * 0.20)
  vg.stroke()

  -- 4D. Beveled steel edge gradient + incandescent white edge + tip glint
  vg.setStrokeGradient(vg.linearGradientCompiled(-r * 0.6, -r * 0.74, -r * 1.86, r * 0.58, SCYTHE_BLADE_STEEL))
  vg.setLineWidth(3.6)
  vg.setLineCap("round")
  vg.beginPath()
  vg.moveTo(-r * 1.86, r * 0.58)
  vg.bezierCurveTo(-r * 1.82, r * 0.36, -r * 1.74, r * 0.14, -r * 1.64, -r * 0.08)
  vg.bezierCurveTo(-r * 1.48, -r * 0.38, -r * 1.18, -r * 0.62, -r * 0.6, -r * 0.74)
  vg.stroke()
  vg.setStrokeGradient(nil)

  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(1.8)
  vg.stroke()

  vg.setFillColor("#ffffff")
  vg.fillRect(-r * 1.86 - 2, r * 0.58 - 2, 4, 4)

  vg.pop()
  vg.pop()
end

local function getHeatGlowCanvas()
  if heatGlowCanvas then return heatGlowCanvas end
  local size = 128
  local half = size * 0.5
  local prevCanvas = love.graphics.getCanvas()
  local off = love.graphics.newCanvas(size, size, { msaa = 0, dpiscale = 1 })
  off:setFilter("linear", "linear")
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setCanvas(off)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setBlendMode("alpha", "alphamultiply")

  vg.push()
  vg.setIdentity()
  local grad = vg.radialGradient(half, half, half * (0.15 / 1.7), half, half, half, {
    { 0.0, "rgba(255, 170, 0, 0.35)" },
    { 0.45, "rgba(230, 80, 20, 0.20)" },
    { 1.0, "rgba(180, 40, 10, 0)" }
  })
  vg.setFillGradient(grad)
  vg.fillCircle(half, half, half)
  vg.pop()

  love.graphics.setCanvas(prevCanvas)
  love.graphics.pop()
  heatGlowCanvas = off
  return off
end

local function getMagmaGrad(baseR)
  local qR = min(84, max(6, floor(baseR + 0.5)))
  local grad = magmaGradCache[qR]
  if not grad then
    grad = vg.radialGradientCompiled(0, 0, qR * 0.1, 0, 0, qR, magmaStops)
    magmaGradCache[qR] = grad
  end
  return grad
end

local function parseColorRgb(rgbStr)
  if type(rgbStr) ~= "string" then return nil end
  local r, g, b = rgbStr:match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
  if r and g and b then
    return tonumber(r) / 255, tonumber(g) / 255, tonumber(b) / 255
  end
  return nil
end

local function drawBossTelegraphs(world, frameCount, alphaMul)
  local lg = love.graphics
  local aMul = alphaMul or 1.0
  local tels = world.bossTelegraphs or {}
  local t = (frameCount or 0) * 0.08
  for i = 1, #tels do
    local tel = tels[i]
    local tx = tel.x
    local ty = tel.y
    if tel.followBoss and tel.boss and not tel.boss.dead then
      tx = (tel.boss.x or tx) + (tel.offsetX or 0)
      ty = (tel.boss.y or ty) + (tel.offsetY or 0)
    end
    local p = min(1, max(0, 1 - (tel.timer or 0) / max(1, tel.maxTimer or 45)))
    local tp = tel.type

    if tp == "MIST_DASH_LANE" then
      local len = tel.length or 320
      local w = tel.width or 70
      local hw = w * 0.5
      local ang = tel.angle or 0
      local fc = frameCount or 0
      vg.push()
      vg.mulAlpha(aMul)
      vg.translate(tx, ty)
      vg.rotate(ang)

      -- Tapered feathered translucent black/dark-crimson mist ribbon (NO boxy rectangle border or < arrows)
      vg.setFillGradient(vg.linearGradientCompiled(-10, 0, len + 24, 0, G_MIST_DASH_STREAM))
      vg.beginPath()
      vg.moveTo(-8, -hw * 0.36)
      vg.bezierCurveTo(len * 0.25, -hw * 0.88, len * 0.68, -hw * 0.72, len + 18, -hw * 0.14)
      vg.lineTo(len + 28, 0)
      vg.lineTo(len + 18, hw * 0.14)
      vg.bezierCurveTo(len * 0.68, hw * 0.72, len * 0.25, hw * 0.88, -8, hw * 0.36)
      vg.closePath()
      vg.fill()
      vg.setFillGradient(nil)

      -- 5 soft drifting dark mist puffs along edges
      for pf = 1, 5 do
        local frac = (pf - 0.5) / 5
        local pxOff = frac * len + sin(fc * 0.08 + pf * 1.9) * 10
        local pyOff = ((pf % 2 == 0) and 1 or -1) * hw * 0.42 + cos(fc * 0.11 + pf * 1.3) * 6
        local pr = hw * (0.48 + 0.16 * sin(fc * 0.09 + pf))
        vg.setFillGradient(vg.radialGradientCompiled(pxOff, pyOff, 2, pxOff, pyOff, pr, G_BLACK_MIST_SOFT))
        vg.fillCircle(pxOff, pyOff, pr, 16)
        vg.setFillGradient(nil)
      end

      -- Advancing dark-crimson mist surge wave sweeping 0 -> len * p
      local surgeLen = max(14, len * p)
      vg.setFillGradient(vg.linearGradientCompiled(0, 0, surgeLen, 0, G_MIST_DASH_SURGE))
      vg.beginPath()
      vg.moveTo(-4, -hw * 0.22)
      vg.quadraticCurveTo(surgeLen * 0.55, -hw * 0.46, surgeLen, 0)
      vg.quadraticCurveTo(surgeLen * 0.55, hw * 0.46, -4, hw * 0.22)
      vg.closePath()
      vg.fill()
      vg.setFillGradient(nil)
      if p > 0.78 then
        local hotA = min(1, (p - 0.78) / 0.22) * 0.72
        vg.push()
        vg.mulAlpha(hotA)
        vg.setFillGradient(vg.radialGradientCompiled(surgeLen, 0, 2, surgeLen, 0, 28, G_MIST_DASH_TIP))
        vg.fillCircle(surgeLen, 0, 28, 16)
        vg.setFillGradient(nil)
        vg.pop()
      end

      -- 10 small black bats darting forward organically inside the mist stream
      for bi = 1, 10 do
        local speed = 0.022 + (bi % 4) * 0.0045
        local u = (fc * speed + bi * 0.137) % 1
        local bx = u * len
        local laneFrac = ((bi * 0.6180339) % 1) - 0.5
        local by = laneFrac * hw * 1.15 + sin(fc * 0.26 + bi * 1.7) * 6.5
        local flap = sin(fc * 0.70 + bi * 1.9) * 5.2
        local bScale = 0.58 + (bi % 3) * 0.14
        local bAlpha = sin(u * PI) * (0.62 + p * 0.34)
        drawSmallBlackBat(bx, by, bScale, flap, 0, bAlpha)
      end

      vg.pop()

    elseif tp == "SCYTHE_CLEAVE" then
      local cr, cg, cb = hexToRgb(tel.color or "#00cec9")
      local r = tel.radius or 135
      local ah = tel.arcHalf or (PI * 0.52)
      local ang = tel.angle or 0
      lg.setColor(cr, cg, cb, 0.14 * aMul)
      lg.arc("fill", tx, ty, r, ang - ah, ang + ah)
      lg.setColor(cr, cg, cb, (0.22 + 0.45 * p) * aMul)
      lg.arc("fill", tx, ty, r * p, ang - ah, ang + ah)
      lg.setColor(cr, cg, cb, 0.65 * aMul)
      lg.setLineWidth(2.2)
      lg.arc("line", tx, ty, r, ang - ah, ang + ah)
      if p > 0.82 then lg.setColor(1, 1, 1, 0.95 * aMul) end
      lg.setLineWidth(p > 0.82 and 4 or 2.8)
      lg.arc("line", "open", tx, ty, r * p, ang - ah, ang + ah)

    elseif tp == "DIMENSIONAL_CLEAVE" then
      local halfLen = (tel.length or 1300) * 0.5
      local w = tel.width or 68
      lg.push()
      lg.translate(tx, ty)
      lg.rotate(tel.angle or 0)
      lg.setColor(0, 206 / 255, 201 / 255, (0.10 + 0.22 * p) * aMul)
      lg.rectangle("fill", -halfLen, -w * 0.5, halfLen * 2, w)
      lg.setColor(232 / 255, 67 / 255, 147 / 255, 0.8 * aMul)
      lg.setLineWidth(1.6)
      lg.line(-halfLen, -w * 0.5, halfLen, -w * 0.5)
      lg.line(-halfLen, w * 0.5, halfLen, w * 0.5)
      if p > 0.85 then
        lg.setColor(1, 1, 1, 0.95 * aMul); lg.setLineWidth(4)
      else
        lg.setColor(0, 206 / 255, 201 / 255, 0.9 * aMul); lg.setLineWidth(2)
      end
      lg.line(-halfLen * p, 0, halfLen * p, 0)
      lg.pop()

    elseif tp == "ASTRAL_METEOR_SEAL" then
      local r = tel.radius or 65
      lg.setColor(30 / 255, 2 / 255, 40 / 255, (0.24 + 0.30 * p) * aMul)
      lg.circle("fill", tx, ty, r)
      lg.setColor(232 / 255, 67 / 255, 147 / 255, (0.45 * p + 0.15) * aMul)
      lg.circle("fill", tx, ty, r * p)
      lg.setColor(232 / 255, 67 / 255, 147 / 255, 0.9 * aMul)
      lg.setLineWidth(2.2)
      lg.circle("line", tx, ty, r)
      lg.setColor(0, 206 / 255, 201 / 255, (p > 0.85 and 1 or 0.8) * aMul)
      local rot = t * 1.0
      local pts = {}
      for k = 0, 5 do
        local a = rot + k * (TAU / 6)
        pts[#pts + 1] = tx + cos(a) * r * 0.5
        pts[#pts + 1] = ty + sin(a) * r * 0.5
      end
      lg.polygon("line", pts)

    elseif tp == "FALLING_ROCK" then
      -- Layer 1 (Ground plane): 2.5D elliptical target, radial cracks & growing impact shadow
      -- Airborne obsidian-magma boulder renders in drawProjectiles (Layer 2, above boss & hero!)
      local r = tel.radius or 44
      local ry = r * 0.72
      local rx = r * (0.28 + 0.72 * p)
      local sry = rx * 0.72
      local seed = tel.seed or ((tx * 0.07 + ty * 0.13) % 10)
      vg.push()
      vg.setIdentity()
      vg.mulAlpha(aMul)

      -- Dark volcanic impact bed
      vg.setFillColor("#18090c", 0.24 + p * 0.16)
      vg.fillEllipse(tx, ty, r, ry, 0, 24)

      -- Soft feathered contact shadow growing tightly toward impact ellipse
      useRadGrad(tx, ty, 2, tx, ty, max(4, rx * 1.12), METEOR_SHADOW_STOPS)
      vg.fillEllipse(tx, ty, rx * 1.12, sry * 1.06, 0, 22)
      vg.setFillGradient(nil)

      if p > 0.45 then
        local hotA = (p - 0.45) / 0.55
        vg.setFillColor("#ff7a24", 0.14 + hotA * 0.22)
        vg.fillEllipse(tx, ty, rx * 0.56, sry * 0.54, 0, 16)
      end

      -- 4 micro-cracks opening as impact approaches
      local cLen = r * (0.22 + 0.62 * p)
      vg.beginPath()
      for ci = 0, 3 do
        local ang = 0.48 + ci * (PI * 0.5) + seed * 0.25
        local ca, sa = cos(ang), sin(ang)
        vg.moveTo(tx + ca * (cLen * 0.15), ty + sa * (cLen * 0.15) * 0.72)
        vg.lineTo(tx + ca * (cLen * 0.58) - sa * 3.0, ty + sa * (cLen * 0.58) * 0.72 + ca * 2.0)
        vg.lineTo(tx + ca * cLen, ty + sa * cLen * 0.72)
      end
      vg.setStrokeColor("#0c0912", 0.85)
      vg.setLineWidth(2.4)
      vg.stroke()
      if p > 0.42 then
        vg.setStrokeColor(p > 0.82 and "#fff3cc" or "#ff8a24", 0.42 + p * 0.52)
        vg.setLineWidth(1.05)
        vg.stroke()
      end

      -- Zero-GC dashed 2.5D elliptical target rim with dark ink bed
      local hotCol = (p > 0.82) and "#fff6cc" or "#f39c12"
      vg.setStrokeColor("#0c0912", 0.72)
      vg.setLineWidth(3.4)
      vg.beginPath()
      for di = 0, 17 do
        local a0 = di * (TAU / 18)
        local am = a0 + (TAU / 18) * 0.28
        local a1 = a0 + (TAU / 18) * 0.56
        vg.moveTo(tx + cos(a0) * r, ty + sin(a0) * ry)
        vg.lineTo(tx + cos(am) * r, ty + sin(am) * ry)
        vg.lineTo(tx + cos(a1) * r, ty + sin(a1) * ry)
      end
      vg.stroke()
      vg.setStrokeColor(hotCol, 0.78 + p * 0.20)
      vg.setLineWidth(1.8)
      vg.stroke()

      -- Contracting amber->cream elliptical warning ring
      local warnRx = r + 1.25 * r * (1 - p)
      local warnRy = warnRx * 0.72
      vg.setStrokeColor(p > 0.85 and "#fff6cc" or "#ff9a36", p > 0.85 and 0.96 or (0.38 + p * 0.58))
      vg.setLineWidth(p > 0.85 and 3.0 or 2.0)
      strokeCleanEllipse(tx, ty, warnRx, warnRy, 28)

      vg.pop()

    elseif tp == "FISSURE_NODE" then
      local r = tel.radius or 30
      local ry = r * 0.76
      local seed = (tel.nodeIndex or 1) * 1.73 + (tx * 0.031) + (ty * 0.017)
      local baseAng = sin(seed * 2.13) * PI
      local j1 = sin(seed * 5.71) * 9
      local j2 = cos(seed * 4.37) * 9

      vg.push()
      vg.setIdentity()
      vg.mulAlpha(aMul)

      -- Jagged 3-segment fracture connecting to previous node
      if tel.originX and tel.originY then
        local ox, oy = tel.originX, tel.originY
        local mx1 = ox + (tx - ox) * 0.34 + j1 * 0.7
        local my1 = oy + (ty - oy) * 0.34 - j2 * 0.7
        local mx2 = ox + (tx - ox) * 0.68 - j2 * 0.7
        local my2 = oy + (ty - oy) * 0.68 + j1 * 0.7
        vg.setStrokeColor(16 / 255, 8 / 255, 12 / 255, 0.80)
        vg.setLineWidth(4.8)
        vg.beginPath()
        vg.moveTo(ox, oy); vg.lineTo(mx1, my1); vg.lineTo(mx2, my2); vg.lineTo(tx, ty)
        vg.stroke()
        vg.setStrokeColor(p > 0.85 and "#fff4c2" or "#e86418")
        vg.setLineWidth(1.6 + p * 1.2)
        vg.stroke()
      end

      -- 2.5D elliptical dark fractured ground bed inside damage radius
      useRadGrad(tx, ty, 2, tx, ty, r * 1.08, FISSURE_BED_STOPS)
      vg.fillEllipse(tx, ty, r * 1.08, ry * 1.08, 0, 22)
      vg.setFillGradient(nil)

      -- Advancing inner elliptical heat glow & beveled double perimeter
      vg.setFillColor(192 / 255, 57 / 255, 18 / 255, 0.14 + p * 0.28)
      vg.fillEllipse(tx, ty, max(2, r * p), max(2, ry * p), 0, 20)
      vg.setStrokeColor("#0c0912", 0.70)
      vg.setLineWidth(p > 0.85 and 4.4 or 3.2)
      strokeCleanEllipse(tx, ty, r, ry, 24)
      vg.setStrokeColor(p > 0.85 and "#fff6cc" or "#e87822")
      vg.setLineWidth(p > 0.85 and 2.8 or 1.7)
      strokeCleanEllipse(tx, ty, r, ry, 24)

      -- 4 deterministic foreshortened branching radial magma cracks heating crimson -> amber -> gold
      local reach = r * (0.28 + 0.72 * p)
      local crackHex = (p > 0.85) and "#fff4c2" or ((p > 0.45) and "#ff9a36" or "#c8381e")
      for b = 0, 3 do
        local a = baseAng + b * (PI * 0.5) + sin(seed + b * 2.4) * 0.28
        local bend = ((b % 2 == 0) and 1 or -1) * (0.18 + abs(sin(seed + b)) * 0.14)
        local p1x = tx + cos(a + bend) * (reach * 0.52)
        local p1y = ty + sin(a + bend) * (reach * 0.52) * 0.76
        local p2x = tx + cos(a) * reach
        local p2y = ty + sin(a) * reach * 0.76
        local forkA = a - bend * 1.9
        local fx = p1x + cos(forkA) * (reach * 0.38)
        local fy = p1y + sin(forkA) * (reach * 0.38) * 0.76

        vg.setStrokeColor("#0c0912", 0.90)
        vg.setLineWidth(3.8)
        vg.beginPath()
        vg.moveTo(tx, ty); vg.lineTo(p1x, p1y); vg.lineTo(p2x, p2y)
        vg.moveTo(p1x, p1y); vg.lineTo(fx, fy)
        vg.stroke()

        vg.setStrokeColor(crackHex)
        vg.setLineWidth(1.4 + p * 0.9)
        vg.stroke()
      end

      -- Incandescent core center spark near detonation
      if p > 0.30 then
        local cR = 2.6 + (p - 0.30) * 5.2
        vg.setFillColor(243 / 255, 130 / 255, 32 / 255, 0.55)
        vg.fillEllipse(tx, ty, cR * 1.45, cR * 1.10, 0, 12)
        vg.setFillColor(p > 0.85 and "#ffffff" or "#fff2bd")
        vg.fillEllipse(tx, ty, cR * 0.72, cR * 0.56, 0, 10)
      end
      vg.pop()

    elseif tp == "ABYSSAL_VOID_RIFT" then
      local r = tel.radius or 52
      lg.setColor(14 / 255, 2 / 255, 24 / 255, (0.25 + 0.35 * p) * aMul)
      lg.circle("fill", tx, ty, r)
      lg.setColor(0, 206 / 255, 201 / 255, (0.40 + 0.45 * p) * aMul)
      lg.circle("fill", tx, ty, r * p)
      lg.setColor(0, 206 / 255, 201 / 255, 0.9 * aMul)
      lg.setLineWidth(2)
      lg.circle("line", tx, ty, r)
      for k = 0, 3 do
        local a = t * 0.75 + k * (PI * 0.5)
        lg.setColor(232 / 255, 67 / 255, 147 / 255, 0.95 * aMul)
        lg.circle("line", tx + cos(a) * r * 0.65, ty + sin(a) * r * 0.65, 3)
      end

    elseif tp == "VAMPIRE_TELEPORT" then
      -- NO purple circle, NO solid ring, NO yellow triangle, NO seal!
      -- ONLY a subtle translucent black ground-mist shadow softly drifting at destination.
      local r = (tel.radius or 72) * (0.45 + 0.65 * p)
      local mistAlpha = (0.12 + 0.30 * sin(p * PI)) * aMul
      vg.push()
      vg.mulAlpha(mistAlpha)
      vg.setFillGradient(vg.radialGradientCompiled(tx, ty + 10, 4, tx, ty + 10, r, G_BLACK_MIST_SOFT))
      vg.fillEllipse(tx, ty + 10, r * 1.15, r * 0.58, sin(t * 0.6) * 0.12, 22)
      vg.setFillGradient(nil)
      vg.pop()

    elseif tp == "SAND_BOIL_BREACH" then
      local r = tel.radius or 86
      local ry = r * 0.72
      local fc = frameCount or 0
      local lockFrac = tel.lockFraction or 0.52
      local isLocked = tel.locked or (p >= lockFrac)
      local isP2 = tel.isPhase2 or ((tel.morph or 0) > 0.5)
      local accentCol = isP2 and "#44f05c" or "#f0a848"
      local jx = isLocked and 0 or sin(fc * 1.7 + i) * 2.2
      local jy = isLocked and 0 or cos(fc * 2.1 + i) * 1.4
      local cx, cy = tx + jx, ty + jy

      vg.push()
      vg.setIdentity()
      vg.mulAlpha(aMul)

      -- 1. Churning depressed sand bed
      useRadGrad(cx, cy, 4, cx, cy, r * 1.08, SAND_BOIL_BED_STOPS)
      vg.fillEllipse(cx, cy, r * 1.08, ry * 1.08, 0, 26)
      vg.setFillGradient(nil)

      -- 2. Two rippling seismic dust rings inside the mound
      for wIdx = 0, 1 do
        local wu = ((fc * 0.048) + wIdx * 0.5 + p * 0.6) % 1
        vg.setStrokeColor(wIdx == 0 and "#e8c588" or "#bd8d4f", (1 - wu) * (isLocked and 0.68 or 0.52))
        vg.setLineWidth(isLocked and 2.1 or 1.6)
        strokeCleanEllipse(cx, cy, max(6, r * (0.28 + 0.72 * wu)), max(4, ry * (0.28 + 0.72 * wu)), 24)
      end

      -- 3. Eight jagged radial sandstone tension cracks
      vg.setStrokeColor("#241208", isLocked and 0.88 or 0.64)
      vg.setLineWidth(isLocked and 2.1 or 1.6)
      vg.beginPath()
      for k = 0, 7 do
        local a = (k / 8) * TAU + 0.18
        local ca, sa = cos(a), sin(a)
        local r0 = r * 0.24
        local r1 = r * (0.78 + (k % 3) * 0.14) * (0.55 + 0.45 * p)
        local mid = (r0 + r1) * 0.52
        local bend = ((k % 2 == 0) and 1 or -1) * 0.15
        vg.moveTo(cx + ca * r0, cy + sa * ry * 0.24)
        vg.lineTo(cx + cos(a + bend) * mid, cy + sin(a + bend) * (mid * 0.72))
        vg.lineTo(cx + ca * r1, cy + sa * (r1 * 0.72))
      end
      vg.stroke()

      -- 4. Clear visual lock-state ring (tracking dashed ochre -> locked gothic ink + contracting fill)
      if not isLocked then
        vg.setStrokeColor("#e8c588", 0.78)
        vg.setLineWidth(2.0)
        vg.setLineDash(DASH_SAND_RING)
        strokeCleanEllipse(cx, cy, r, ry, 30)
        vg.setLineDash(nil)
      else
        local lockP = min(1, max(0, (p - lockFrac) / max(0.05, 1 - lockFrac)))
        local hotCol = (p > 0.85) and (isP2 and "#c8ffcb" or "#fff6cc") or accentCol
        vg.setFillColor(isP2 and 0.26 or 0.94, isP2 and 0.94 or 0.66, isP2 and 0.36 or 0.28, 0.14 + lockP * 0.26)
        vg.fillEllipse(cx, cy, max(4, r * lockP), max(3, ry * lockP), 0, 24)
        vg.setStrokeColor("#140b07", 0.94)
        vg.setLineWidth(4.4)
        strokeCleanEllipse(cx, cy, r, ry, 30)
        vg.setStrokeColor(hotCol, 0.94)
        vg.setLineWidth(2.2)
        strokeCleanEllipse(cx, cy, r, ry, 30)
        local cRx = max(5, r * (1 - lockP * 0.82))
        local cRy = max(4, ry * (1 - lockP * 0.82))
        vg.setStrokeColor(hotCol, 0.82)
        vg.setLineWidth(p > 0.85 and 3.0 or 1.8)
        strokeCleanEllipse(cx, cy, cRx, cRy, 24)

        -- Four converging triangular fang marks pointing inward when sand boil locks
        local fangAlpha = 0.28 + 0.72 * lockP
        local baseDist = r * (1.05 - lockP * 0.20)
        local tipDist = r * (0.62 - lockP * 0.30)
        local spread = 0.14 + 0.04 * lockP
        local bevelCol = isP2 and "#8ff79d" or "#efe2c4"
        for k = 0, 3 do
          local a = (k * 0.5 + 0.25) * PI
          local aL, aR = a - spread, a + spread
          local b1x, b1y = cx + cos(aL) * baseDist, cy + sin(aL) * baseDist * 0.72
          local b2x, b2y = cx + cos(aR) * baseDist, cy + sin(aR) * baseDist * 0.72
          local ftx, fty = cx + cos(a) * tipDist, cy + sin(a) * tipDist * 0.72

          -- Layer 1: cast sand shadow
          vg.setFillColor("#140b07", 0.44 * fangAlpha)
          vg.beginPath()
          vg.moveTo(b1x, b1y + 3)
          vg.lineTo(ftx, fty + 3)
          vg.lineTo(b2x, b2y + 3)
          vg.closePath()
          vg.fill()

          -- Layer 2: dark gothic-ink fang silhouette
          vg.setFillColor("#1d0f08", 0.86 * fangAlpha)
          vg.setStrokeColor("#140b07", 0.94 * fangAlpha)
          vg.setLineWidth(1.8)
          vg.beginPath()
          vg.moveTo(b1x, b1y)
          vg.lineTo(ftx, fty)
          vg.lineTo(b2x, b2y)
          vg.closePath()
          vg.fill()
          vg.stroke()

          -- Layer 3: narrow ivory/acid bevel & sharp tip highlight
          local m1x, m1y = b1x + (b2x - b1x) * 0.28, b1y + (b2y - b1y) * 0.28
          local m2x, m2y = b1x + (b2x - b1x) * 0.62, b1y + (b2y - b1y) * 0.62
          vg.setFillColor(bevelCol, 0.74 * fangAlpha)
          vg.beginPath()
          vg.moveTo(m1x, m1y)
          vg.lineTo(ftx, fty)
          vg.lineTo(m2x, m2y)
          vg.closePath()
          vg.fill()

          local h1x, h1y = ftx + (m1x - ftx) * 0.36, fty + (m1y - fty) * 0.36
          local h2x, h2y = ftx + (m2x - ftx) * 0.36, fty + (m2y - fty) * 0.36
          vg.setFillColor(hotCol, 0.88 * fangAlpha)
          vg.beginPath()
          vg.moveTo(h1x, h1y)
          vg.lineTo(ftx, fty)
          vg.lineTo(h2x, h2y)
          vg.closePath()
          vg.fill()
        end
      end

      -- 5. Eight boiling sand grains/clods popping upward
      for g = 1, 8 do
        local age = ((fc * 0.055 + g * 0.137) % 1)
        local ang = g * 0.82 + 0.35
        local gr = r * (0.20 + (g % 3) * 0.22)
        local gx = cx + cos(ang) * gr
        local gy = cy + sin(ang) * gr * 0.72 - sin(age * PI) * (14 + (g % 3) * 7) * (0.55 + 0.45 * p)
        vg.setFillColor((g % 3 == 0 and isP2) and "#44f05c" or ((g % 2 == 0) and "#f0d5a0" or "#82643d"), (1 - age * 0.65) * 0.90)
        vg.fillCircle(gx, gy, max(1.2, (g % 2 == 0) and 2.6 or 2.0), 6)
      end
      vg.pop()

    elseif tp == "SAND_LEAP_LAND" then
      local r = tel.radius or 104
      local ry = r * 0.62
      local isP2 = tel.isPhase2 or ((tel.morph or 0) > 0.5)
      local fc = frameCount or 0
      local lowQ = graphicsQuality.isPerformance()
      local convP = min(1, max(0, p / 0.88))

      vg.push()
      vg.setIdentity()
      vg.mulAlpha(aMul)

      -- 1. Soft agitated sand veil on solid ground (zero corridor, zero hard border)
      useRadGrad(tx, ty, 6, tx, ty, r * 1.08, isP2 and LEAP_LAND_FX.veilF2 or LEAP_LAND_FX.veilF1)
      vg.fillEllipse(tx, ty, r * 1.08, ry * 1.08, 0, lowQ and 16 or 24)
      vg.setFillGradient(nil)

      -- 2. Growing dark shadow of the plunging leviathan
      local shScale = 0.24 + 0.80 * p
      vg.push()
      vg.mulAlpha(0.42 + 0.56 * p)
      useRadGrad(tx, ty, 4, tx, ty, max(8, r * shScale * 1.04), METEOR_SHADOW_STOPS)
      vg.fillEllipse(tx, ty, r * shScale * 1.04, ry * shScale * 1.04, 0, lowQ and 18 or 26)
      vg.setFillGradient(nil)
      vg.pop()

      -- 3. Four discontinuous trembling sand-ripple arcs (replaces bicycle spokes & thick black ring)
      vg.setLineCap("round")
      vg.setLineJoin("round")
      local arcSteps = lowQ and 7 or 10
      local arcs = LEAP_LAND_FX.arcs
      local shArcCol = isP2 and "#160d18" or "#2d170a"
      local litArcCol = isP2 and "#7d6a5c" or (p > 0.82 and "#fff2c6" or "#e8c482")
      local ampArc = 1.0 + 2.2 * p
      for ai = 1, #arcs do
        local arc = arcs[ai]
        vg.setStrokeColor(shArcCol, 0.36 + 0.30 * p)
        vg.setLineWidth(2.6)
        vg.beginPath()
        for s = 0, arcSteps do
          local u = s / arcSteps
          local a = arc.a0 + (arc.a1 - arc.a0) * u + arc.jit * sin(u * PI * 2.0 + arc.phase)
          local rr = arc.rMul + sin(fc * 0.52 + s * 1.35 + arc.phase) * (ampArc / max(24, r))
          local px = tx + cos(a) * r * rr
          local py = ty + sin(a) * ry * rr + 1.4
          if s == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
        end
        vg.stroke()

        vg.setStrokeColor(litArcCol, 0.50 + 0.40 * p)
        vg.setLineWidth(1.65)
        vg.beginPath()
        for s = 0, arcSteps do
          local u = s / arcSteps
          local a = arc.a0 + (arc.a1 - arc.a0) * u + arc.jit * sin(u * PI * 2.0 + arc.phase)
          local rr = arc.rMul + sin(fc * 0.52 + s * 1.35 + arc.phase) * (ampArc / max(24, r))
          local px = tx + cos(a) * r * rr
          local py = ty + sin(a) * ry * rr
          if s == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
        end
        vg.stroke()

        if isP2 and p > 0.70 then
          vg.setStrokeColor("#2cd646", 0.22 + 0.28 * ((p - 0.70) / 0.30))
          vg.setLineWidth(1.0)
          vg.stroke()
        end
      end

      -- 4. Converging dust/light wave closing smoothly toward center as p -> 0.88 (open segmented arcs)
      local innerR = max(8, r * (1.04 - convP * 0.86))
      local innerRy = innerR * 0.62
      local rot = convP * 0.35
      local cSteps = lowQ and 6 or 8
      local haloCol = isP2 and "#18a836" or "#f0a848"
      local coreCol = p > 0.78 and (isP2 and "#8ef59d" or "#fff4cc") or (isP2 and "#2cd646" or "#f0c878")
      for q = 0, 3 do
        local qa0 = rot + q * (PI * 0.5) + 0.14
        local qa1 = qa0 + 1.26
        vg.setStrokeColor(haloCol, isP2 and (0.13 + 0.16 * convP) or (0.16 + 0.22 * convP))
        vg.setLineWidth(4.6 - 1.6 * convP)
        vg.beginPath()
        for s = 0, cSteps do
          local a = qa0 + (qa1 - qa0) * (s / cSteps)
          local px = tx + cos(a) * innerR
          local py = ty + sin(a) * innerRy
          if s == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
        end
        vg.stroke()

        vg.setStrokeColor(coreCol, isP2 and (0.40 + 0.36 * convP) or (0.48 + 0.44 * convP))
        vg.setLineWidth(p > 0.78 and 2.3 or 1.6)
        vg.stroke()
      end

      -- 5. Sand grains bouncing vertically in the tremor zone
      local grains = LEAP_LAND_FX.grains
      local gStep = lowQ and 2 or 1
      for gi = 1, #grains, gStep do
        local g = grains[gi]
        local hop = abs(sin((fc * g.rate + g.phase) * PI))
        local gx = tx + cos(g.a) * r * g.rF
        local gy = ty + sin(g.a) * ry * g.rF - hop * g.h * (0.35 + 0.65 * p)
        local gCol
        if isP2 then
          gCol = (gi % 5 == 0 and "#2cd646") or (g.lit and "#8d7964" or "#3d2d30")
        else
          gCol = g.lit and "#f0d5a0" or "#8c5c2d"
        end
        vg.setFillColor(gCol, (0.38 + 0.52 * p) * (0.55 + 0.45 * hop))
        vg.fillCircle(gx, gy, g.sz, 5)
      end

      vg.setFillGradient(nil)
      vg.pop()

    elseif tp == "SAND_COIL_LANE" then
      local len = tel.length or 340
      local ang = tel.angle or 0
      local fc = frameCount or 0
      local isP2 = tel.isPhase2 or ((tel.morph or 0) > 0.5)
      local lockFrac = tel.lockFraction or 0.55
      local isLocked = (tel.locked == true) or (p >= lockFrac)
      local lockT = isLocked and min(1, max(0.08, (p - lockFrac) / max(0.08, 1.0 - lockFrac))) or 0
      local pulse = 0.84 + 0.16 * sin(fc * 0.52)
      local washEnd = len * 0.92
      local crackCol = isP2 and "#120918" or "#241208"
      local rimCol = isP2 and "#2cd646" or "#e8c482"

      vg.push()
      vg.mulAlpha(aMul)
      vg.translate(tx, ty)
      vg.rotate(ang)

      -- 1. Soft borderless wind-wash depression in the sand (1 convex quad, fades to alpha=0)
      vg.push()
      vg.mulAlpha(0.38 + 0.42 * lockT)
      useLinGrad(28, 0, washEnd, 0, isP2 and COIL_WIND_WASH_F2 or COIL_WIND_WASH_F1)
      vg.beginPath()
      vg.moveTo(28, -12)
      vg.lineTo(washEnd, -16)
      vg.lineTo(washEnd, 16)
      vg.lineTo(28, 12)
      vg.closePath()
      vg.fill()
      vg.setFillGradient(nil)
      vg.pop()

      -- 2. Discontinuous seismic sand fissure (tactical alignment cue toward outcrops, zero race-track box)
      vg.setLineJoin("bevel")
      vg.setLineCap("round")
      local darkA = 0.34 + 0.50 * lockT
      local litA = (isP2 and (0.30 + 0.54 * lockT) or (0.30 + 0.56 * lockT)) * pulse
      local darkW = 1.9 + 1.2 * lockT
      local litW = 1.2 + 0.60 * lockT

      vg.setStrokeColor(crackCol, darkA)
      vg.setLineWidth(darkW)
      vg.beginPath()
      for k = 1, #COIL_FISSURE_SEGS do
        local fs = COIL_FISSURE_SEGS[k]
        local x0 = fs.u0 * len
        local x1 = fs.u1 * len
        local xm = (x0 + x1) * 0.5
        vg.moveTo(x0, fs.y0)
        vg.lineTo(xm, fs.ym)
        vg.lineTo(x1, fs.y1)
        if lockT > 0.05 and (k == 2 or k == 4) then
          local dir = (k == 2) and -1 or 1
          vg.moveTo(xm, fs.ym)
          vg.lineTo(xm + 16, fs.ym + dir * (11 + 4 * lockT))
        end
      end
      vg.stroke()

      vg.setStrokeColor(rimCol, litA)
      vg.setLineWidth(litW)
      vg.beginPath()
      for k = 1, #COIL_FISSURE_SEGS do
        local fs = COIL_FISSURE_SEGS[k]
        local x0 = fs.u0 * len
        local x1 = fs.u1 * len
        local xm = (x0 + x1) * 0.5
        vg.moveTo(x0, fs.y0 + 1.2)
        vg.lineTo(xm, fs.ym + 1.2)
        vg.lineTo(x1, fs.y1 + 1.2)
        if lockT > 0.05 and (k == 2 or k == 4) then
          local dir = (k == 2) and -1 or 1
          vg.moveTo(xm, fs.ym + 1.2)
          vg.lineTo(xm + 15, fs.ym + 1.2 + dir * (10 + 3 * lockT))
        end
      end
      vg.stroke()

      -- 3. Three short low-altitude wind/dust streaks streaming forward from Apophis' jaws
      local streakSpan = len * 0.86 - 26
      for i = 1, #COIL_WIND_STREAKS do
        local ws = COIL_WIND_STREAKS[i]
        local u = (fc * ws.speed + ws.phase) % 1
        local env = sin(u * PI)
        if env > 0.06 then
          local sx0 = 26 + u * streakSpan
          local sx1 = min(len * 0.94, sx0 + ws.len * (0.65 + 0.35 * lockT))
          local sxm = (sx0 + sx1) * 0.5
          local sy = ws.yOff + sin(fc * 0.14 + i * 2.1) * 2.4
          if isP2 then
            local isSubtleEm = (i == 2)
            vg.setStrokeColor(isSubtleEm and "#2cd646" or "#a89480", env * (isSubtleEm and (0.38 + 0.24 * lockT) or (0.48 + 0.28 * lockT)))
          else
            vg.setStrokeColor((i == 2) and "#f2dcad" or "#d9aa6a", env * (0.50 + 0.30 * lockT))
          end
          vg.setLineWidth(ws.w + 0.35 + lockT * 0.50)
          vg.beginPath()
          vg.moveTo(sx0, sy)
          vg.lineTo(sxm, sy + ws.bow)
          vg.lineTo(sx1, sy - ws.bow * 0.35)
          vg.stroke()
        end
      end

      -- 4. Vibrating sand grains (and restrained emerald jaw sparks in P2, zero flat #c8ffcb)
      for g = 1, #COIL_SAND_GRAINS do
        local gr = COIL_SAND_GRAINS[g]
        local u = (fc * gr.speed + gr.phase) % 1
        local env = sin(u * PI)
        if env > 0.06 then
          local maxX = (isP2 and gr.spark) and 190 or (len * 0.88)
          local gx = 26 + u * max(40, maxX - 26)
          local gy = gr.yOff + sin(fc * 0.42 + g * 1.9) * (1.8 + 1.8 * lockT)
          if isP2 then
            if gr.spark then
              vg.setFillColor((g == 2) and "#44f05c" or "#2cd646", env * (0.58 + 0.28 * lockT))
              vg.fillCircle(gx, gy, gr.r * 0.92, 5)
            else
              vg.setFillColor("#8d7964", env * (0.48 + 0.26 * lockT))
              vg.fillCircle(gx, gy, gr.r, 5)
            end
          else
            vg.setFillColor((g % 2 == 0) and "#f0d5a0" or "#bd8d4f", env * (0.52 + 0.30 * lockT))
            vg.fillCircle(gx, gy, gr.r, 5)
          end
        end
      end

      vg.pop()

    elseif tp == "SAND_TAIL_SWEEP" then
      local r = tel.radius or 165
      local rIn = max(18, r * 0.16)
      local ang = tel.angle or 0
      local arcHalf = tel.arcHalf or (PI * 0.44)
      local sweepDir = (tel.sweepDir == -1) and -1 or 1
      local startA = ang - sweepDir * arcHalf
      local spanA = sweepDir * arcHalf * 2.0
      local endA = startA + spanA
      local fc = frameCount or 0
      local isP2 = tel.isPhase2 or ((tel.morph or 0) > 0.5)
      local lockT = (p > 0.72) and ((p - 0.72) / 0.28) or 0
      local lockPulse = (lockT > 0) and (lockT * (0.62 + 0.38 * sin(fc * 0.72))) or 0
      local accentCol = isP2 and "#44f05c" or "#f0c46c"
      local hotCol = isP2 and "#c8ffcb" or "#fff4c6"
      local rimCol = (lockT > 0.25) and hotCol or accentCol
      local rimA = min(1, 0.82 + 0.18 * p)
      local rimW = (lockT > 0) and (2.4 + 0.8 * lockPulse) or 2.3
      local segsN = 14

      vg.push()
      vg.mulAlpha(aMul)
      vg.translate(tx, ty)

      -- 1. High-contrast dark sector band (14 strictly convex radial trapezoids, zero triangulation)
      useRadGrad(0, 0, rIn * 0.4, 0, 0, r, SAND_TAIL_SWEEP_STOPS)
      local prevA = startA
      local pca, psa = cos(prevA), sin(prevA)
      for k = 1, segsN do
        local curA = startA + spanA * (k / segsN)
        local cca, csa = cos(curA), sin(curA)
        vg.beginPath()
        vg.moveTo(pca * rIn, psa * rIn)
        vg.lineTo(pca * r, psa * r)
        vg.lineTo(cca * r, csa * r)
        vg.lineTo(cca * rIn, csa * rIn)
        vg.closePath()
        vg.fill()
        prevA, pca, psa = curA, cca, csa
      end
      vg.setFillGradient(nil)

      -- 2. Advancing whip charge sweep fill (from cocked edge across arc)
      local chargeSegs = max(1, floor(segsN * p + 0.5))
      local chargeSpan = spanA * p
      if p > 0.02 then
        vg.setFillColor((lockT > 0.25) and hotCol or accentCol, (0.12 + 0.11 * p) + 0.12 * lockPulse)
        local pa = startA
        local px0, py0 = cos(pa), sin(pa)
        for k = 1, chargeSegs do
          local ca = startA + chargeSpan * (k / chargeSegs)
          local cx0, cy0 = cos(ca), sin(ca)
          vg.beginPath()
          vg.moveTo(px0 * rIn, py0 * rIn)
          vg.lineTo(px0 * r, py0 * r)
          vg.lineTo(cx0 * r, cy0 * r)
          vg.lineTo(cx0 * rIn, cy0 * rIn)
          vg.closePath()
          vg.fill()
          pa, px0, py0 = ca, cx0, cy0
        end
      end

      -- 3. Final 25% lock pulse ring inside outer arc
      if lockPulse > 0.01 then
        vg.setLineCap("round")
        vg.beginPath()
        for k = 0, segsN do
          local ca = startA + spanA * (k / segsN)
          local px, py = cos(ca) * (r * 0.90), sin(ca) * (r * 0.90)
          if k == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
        end
        vg.setStrokeColor(accentCol, 0.28 * lockPulse)
        vg.setLineWidth(14.0)
        vg.stroke()
        vg.setStrokeColor(hotCol, 0.48 * lockPulse)
        vg.setLineWidth(3.4)
        vg.stroke()
      end

      -- 4. Outer arc + inner arc + side boundary rays (ink + high-contrast gold/emerald rim)
      vg.setLineJoin("round")
      vg.setLineCap("round")
      for pass = 1, 2 do
        local isInk = (pass == 1)
        vg.setStrokeColor(isInk and "#140b07" or rimCol, isInk and 0.92 or rimA)
        vg.setLineWidth(isInk and 4.8 or rimW)
        vg.beginPath()
        for k = 0, segsN do
          local ca = startA + spanA * (k / segsN)
          local px, py = cos(ca) * r, sin(ca) * r
          if k == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
        end
        for k = segsN, 0, -1 do
          local ca = startA + spanA * (k / segsN)
          vg.lineTo(cos(ca) * rIn, sin(ca) * rIn)
        end
        vg.closePath()
        vg.stroke()
      end

      -- 5. Sweeping front edge indicator ray
      local frontA = startA + spanA * p
      local fca, fsa = cos(frontA), sin(frontA)
      vg.setStrokeColor("#140b07", 0.78)
      vg.setLineWidth(4.0)
      vg.beginPath()
      vg.moveTo(fca * rIn, fsa * rIn)
      vg.lineTo(fca * r, fsa * r)
      vg.stroke()
      vg.setStrokeColor(hotCol, 0.92)
      vg.setLineWidth(1.8)
      vg.stroke()

      -- 6. Three wide directional chevrons sweeping along mid-arc in sweepDir
      vg.setLineJoin("bevel")
      vg.setLineCap("round")
      local midR = r * 0.62
      local cSpan = r * 0.155
      local cCol = (lockT > 0.15) and hotCol or accentCol
      for cIdx = 0, 2 do
        local cu = ((fc * 0.044) + cIdx * 0.333) % 1.0
        local cEnv = sin(cu * PI)
        local cAlpha = (0.28 + 0.72 * cEnv) * (0.85 + 0.15 * p)
        local ca = startA + spanA * cu
        local cx = cos(ca) * midR
        local cy = sin(ca) * midR
        local tanAng = ca + sweepDir * (PI * 0.5)
        vg.push()
        vg.translate(cx, cy)
        vg.rotate(tanAng)
        vg.setStrokeColor("#140b07", cAlpha)
        vg.setLineWidth(6.0)
        vg.beginPath()
        vg.moveTo(-10, -cSpan)
        vg.lineTo(13, 0)
        vg.lineTo(-10, cSpan)
        vg.stroke()
        vg.setStrokeColor(cCol, cAlpha)
        vg.setLineWidth(3.2)
        vg.beginPath()
        vg.moveTo(-10, -cSpan)
        vg.lineTo(13, 0)
        vg.lineTo(-10, cSpan)
        vg.stroke()
        vg.pop()
      end

      -- 7. Outer rim disturbed sand/emerald sparks
      for g = 1, 6 do
        local gu = (fc * 0.032 + g * 0.167) % 1.0
        local ga = startA + spanA * gu
        local gr = r * (0.88 + (g % 2) * 0.08)
        vg.setFillColor((g % 3 == 0 and isP2) and "#44f05c" or "#f0d5a0", sin(gu * PI) * 0.84)
        vg.fillCircle(cos(ga) * gr, sin(ga) * gr, (g % 2 == 0) and 2.6 or 1.9, 6)
      end
      vg.pop()

    elseif tp == "SAND_RING_GAP" then
      local r = tel.radius or 175
      local rIn = max(18, r - 30)
      local rOut = r + 24
      local startA = tel.angle or 0
      local sweepDir = (tel.sweepDir == -1) and -1 or 1
      local gapHalf = tel.gapHalf or (32.5 * PI / 180)
      local arcSpan = TAU - gapHalf * 2
      local spanA = sweepDir * arcSpan
      local gapAng = tel.gapAng or (startA - sweepDir * gapHalf)
      local gapStart = gapAng - gapHalf
      local gapEnd = gapAng + gapHalf
      local windupF = max(1, tel.windupFrames or 28)
      local ringF = max(1, tel.ringFrames or 72)
      local elapsed = max(0, (tel.maxTimer or (windupF + ringF)) - (tel.timer or 0))
      local isActive = (elapsed > windupF)
      local windP = min(1, elapsed / windupF)
      local ringP = isActive and min(1, (elapsed - windupF) / ringF) or 0
      local fc = frameCount or 0
      local pulse = 0.5 + 0.5 * sin(fc * (isActive and 0.28 or 0.18))
      local segsN = 22
      local gapSegs = 8

      vg.push()
      vg.mulAlpha(aMul)
      vg.translate(tx, ty)

      -- 1. Dark obsidian-emerald coil lane (~295°, strictly convex radial trapezoids, zero triangulation)
      useRadGrad(0, 0, rIn * 0.35, 0, 0, rOut, SAND_RING_STOPS)
      local pca, psa = cos(startA), sin(startA)
      for k = 1, segsN do
        local ca = startA + spanA * (k / segsN)
        local cca, csa = cos(ca), sin(ca)
        vg.beginPath()
        vg.moveTo(pca * rIn, psa * rIn)
        vg.lineTo(pca * rOut, psa * rOut)
        vg.lineTo(cca * rOut, csa * rOut)
        vg.lineTo(cca * rIn, csa * rIn)
        vg.closePath()
        vg.fill()
        pca, psa = cca, csa
      end
      vg.setFillGradient(nil)

      -- 2. Swept wall energy fill (advancing emerald trace during SERPENT_RING)
      local fillFrac = isActive and ringP or (windP * 0.14)
      if fillFrac > 0.01 then
        local fillSegs = max(1, floor(segsN * fillFrac + 0.5))
        local fillSpan = spanA * fillFrac
        vg.setFillColor("#44f05c", isActive and (0.14 + 0.08 * pulse) or 0.11)
        local px0, py0 = cos(startA), sin(startA)
        for k = 1, fillSegs do
          local ca = startA + fillSpan * (k / fillSegs)
          local cx0, cy0 = cos(ca), sin(ca)
          vg.beginPath()
          vg.moveTo(px0 * rIn, py0 * rIn)
          vg.lineTo(px0 * rOut, py0 * rOut)
          vg.lineTo(cx0 * rOut, cy0 * rOut)
          vg.lineTo(cx0 * rIn, cy0 * rIn)
          vg.closePath()
          vg.fill()
          px0, py0 = cx0, cy0
        end
      end

      -- 3. Bright luminous safe escape gap (~65° mint/gold exit corridor)
      vg.setFillColor("#a7ffbe", 0.14 + 0.10 * pulse)
      local gpx, gpy = cos(gapStart), sin(gapStart)
      for k = 1, gapSegs do
        local ga = gapStart + (gapEnd - gapStart) * (k / gapSegs)
        local gcx, gcy = cos(ga), sin(ga)
        vg.beginPath()
        vg.moveTo(gpx * (rIn - 6), gpy * (rIn - 6))
        vg.lineTo(gpx * (rOut + 20), gpy * (rOut + 20))
        vg.lineTo(gcx * (rOut + 20), gcy * (rOut + 20))
        vg.lineTo(gcx * (rIn - 6), gcy * (rIn - 6))
        vg.closePath()
        vg.fill()
        gpx, gpy = gcx, gcy
      end

      -- 4. Coil wall borders (ink + emerald)
      vg.setLineJoin("round")
      vg.setLineCap("round")
      for pass = 1, 2 do
        local isInk = (pass == 1)
        vg.setStrokeColor(isInk and "#140b0a" or "#44f05c", isInk and 0.90 or (0.72 + 0.20 * pulse))
        vg.setLineWidth(isInk and 4.6 or 2.0)
        vg.beginPath()
        for k = 0, segsN do
          local ca = startA + spanA * (k / segsN)
          local px, py = cos(ca) * rOut, sin(ca) * rOut
          if k == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
        end
        for k = segsN, 0, -1 do
          local ca = startA + spanA * (k / segsN)
          vg.lineTo(cos(ca) * rIn, sin(ca) * rIn)
        end
        vg.closePath()
        vg.stroke()
      end

      -- 5. Escape gap glowing double-arch (gold outer + mint inner, unmistakable safe route)
      for pass = 1, 2 do
        local isInk = (pass == 1)
        vg.setStrokeColor(isInk and "#1b2410" or "#ffe48f", isInk and 0.85 or (0.86 + 0.14 * pulse))
        vg.setLineWidth(isInk and 6.2 or 3.0)
        vg.beginPath()
        for k = 0, gapSegs do
          local ga = gapStart + (gapEnd - gapStart) * (k / gapSegs)
          local px, py = cos(ga) * (r + 12), sin(ga) * (r + 12)
          if k == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
        end
        vg.stroke()

        vg.setStrokeColor(isInk and "#0d2415" or "#b8ffca", isInk and 0.85 or (0.90 + 0.10 * pulse))
        vg.setLineWidth(isInk and 5.2 or 2.4)
        vg.beginPath()
        for k = 0, gapSegs do
          local ga = gapStart + (gapEnd - gapStart) * (k / gapSegs)
          local px, py = cos(ga) * (r - 12), sin(ga) * (r - 12)
          if k == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
        end
        vg.stroke()
      end

      -- 6. Coil direction chevrons along the ~295° wall
      vg.setLineJoin("bevel")
      for cIdx = 0, 4 do
        local cu = (fc * 0.018 + cIdx * 0.20) % 1.0
        local ca = startA + spanA * cu
        local cEnv = sin(cu * PI)
        local cA = (0.28 + 0.62 * cEnv)
        vg.push()
        vg.translate(cos(ca) * r, sin(ca) * r)
        vg.rotate(ca + sweepDir * (PI * 0.5))
        vg.setStrokeColor("#140b0a", cA)
        vg.setLineWidth(4.8)
        vg.beginPath(); vg.moveTo(-8, -10); vg.lineTo(10, 0); vg.lineTo(-8, 10); vg.stroke()
        vg.setStrokeColor("#44f05c", cA)
        vg.setLineWidth(2.4)
        vg.beginPath(); vg.moveTo(-8, -10); vg.lineTo(10, 0); vg.lineTo(-8, 10); vg.stroke()
        vg.pop()
      end

      -- 7. Outward luminous escape chevrons centered in the safe gap
      for gIdx = 0, 1 do
        local gu = (fc * 0.036 + gIdx * 0.50) % 1.0
        local gr = (r - 20) + gu * 56
        local ga = sin(gu * PI) * (0.45 + 0.55 * pulse)
        vg.push()
        vg.translate(cos(gapAng) * gr, sin(gapAng) * gr)
        vg.rotate(gapAng)
        vg.setStrokeColor("#0e2414", ga)
        vg.setLineWidth(5.8)
        vg.beginPath(); vg.moveTo(-9, -15); vg.lineTo(11, 0); vg.lineTo(-9, 15); vg.stroke()
        vg.setStrokeColor((gIdx == 0) and "#b8ffca" or "#ffe48f", ga)
        vg.setLineWidth(3.0)
        vg.beginPath(); vg.moveTo(-9, -15); vg.lineTo(11, 0); vg.lineTo(-9, 15); vg.stroke()
        vg.pop()
      end

      -- 8. Center lunge warning reticle when active coil nears completion (>52%)
      if isActive and ringP > 0.52 then
        local cFade = (ringP - 0.52) / 0.48
        local cr = 26 + (1 - cFade) * 16
        local rA = (0.38 + 0.50 * cFade) * (0.78 + 0.22 * pulse)
        vg.setStrokeColor("#140b08", rA * 0.85)
        vg.setLineWidth(4.4)
        strokeCleanCircle(0, 0, cr, 20)
        vg.setStrokeColor("#ffcf66", rA)
        vg.setLineWidth(2.2)
        strokeCleanCircle(0, 0, cr, 20)
        for tk = 0, 3 do
          local ta = tk * (PI * 0.5)
          local tca, tsa = cos(ta), sin(ta)
          vg.beginPath()
          vg.moveTo(tca * (cr - 8), tsa * (cr - 8))
          vg.lineTo(tca * (cr + 7), tsa * (cr + 7))
          vg.stroke()
        end
      end

      vg.pop()

    else
      -- REPULSION / BLOOD_BURST_GEYSER / DEFAULT
      local cr, cg, cb = hexToRgb(tel.color or "#e74c3c")
      if tp == "REPULSION" then cr, cg, cb = 1, 23 / 255, 68 / 255 end
      local r = tel.radius or 60
      lg.setColor(cr, cg, cb, 0.14 * aMul)
      lg.circle("fill", tx, ty, r)
      lg.setColor(cr, cg, cb, (0.22 + 0.46 * p) * aMul)
      lg.circle("fill", tx, ty, r * p)
      lg.setColor(cr, cg, cb, 0.85 * aMul)
      lg.setLineWidth(2.4)
      lg.circle("line", tx, ty, r)
    end
  end
end

local function drawBossShockwaves(world, frameCount, alphaMul)
  local lg = love.graphics
  local aMul = alphaMul or 1.0
  local waves = world.bossShockwaves or {}
  local t = (frameCount or 0) * 0.06
  for i = 1, #waves do
    local sw = waves[i]
    if not sw.visualHidden then
    local alpha = max(0, 1 - (sw.radius or 16) / max(1, sw.maxRadius or 240)) * aMul
    if alpha > 0.01 then
      local cr, cg, cb = parseColorRgb(sw.colorRgb)
      if not cr then cr, cg, cb = hexToRgb(sw.color or "#e67e22") end
      local r = sw.radius
      local aspY = sw.aspectY
      local useIso = (aspY ~= nil and aspY > 0 and aspY ~= 1)
      if useIso then
        lg.push()
        lg.translate(sw.x, sw.y)
        lg.scale(1, aspY)
        lg.setColor(cr, cg, cb, alpha * 0.28)
        lg.setLineWidth(min(22, 12 + r * 0.04))
        lg.circle("line", 0, 0, r)
        lg.setColor(cr, cg, cb, alpha * 0.84)
        lg.setLineWidth(sw.thickness or 4.8)
        lg.circle("line", 0, 0, r)
        lg.setColor(1, 1, 1, alpha * 0.96)
        lg.setLineWidth(1.8)
        lg.circle("line", 0, 0, r)
        lg.pop()
      else
        lg.setColor(cr, cg, cb, alpha * 0.28)
        lg.setLineWidth(min(22, 12 + r * 0.04))
        lg.circle("line", sw.x, sw.y, r)
        lg.setColor(cr, cg, cb, alpha * 0.84)
        lg.setLineWidth(sw.thickness or 4.8)
        lg.circle("line", sw.x, sw.y, r)
        lg.setColor(1, 1, 1, alpha * 0.96)
        lg.setLineWidth(1.8)
        lg.circle("line", sw.x, sw.y, r)
      end
      if r > 22 and alpha > 0.16 then
        local pts = sw.isReaperWave and 10 or 8
        local yScale = useIso and aspY or 1
        for k = 0, pts - 1 do
          local a = t + k * (TAU / pts)
          local px = sw.x + cos(a) * r
          local py = sw.y + sin(a) * r * yScale
          lg.setColor(1, 1, 1, alpha * 0.9)
          lg.circle("fill", px, py, 2.2 * alpha)
        end
      end
    end
    end
  end
end

local function drawApophisQuicksandMaw(boss, qm, fc, projAlpha)
  if not qm or not qm.active then return end
  local cx, cy = qm.x or (boss and boss.x or 0), qm.y or (boss and boss.y or 0)
  local r = qm.radius or 250
  local ry = r * 0.68
  local biteR = qm.biteRadius or 95
  local biteRy = biteR * 0.68
  local isP2 = qm.isPhase2 or (boss and boss.phase == 2)
  local prog = min(1, max(0, qm.progress or 0))
  local bProg = min(1, max(0, qm.breakProgress or 0))
  local climaxT = (prog > 0.65) and ((prog - 0.65) / 0.35) or 0
  local accentHex = isP2 and "#44f05c" or "#f0a848"
  local spin = fc * ((isP2 and 0.048 or 0.036) + climaxT * 0.022)
  local simpleEffects = graphicsQuality.isPerformance()

  vg.reset()
  vg.push()
  vg.setAlpha(projAlpha * (qm.windup and 0.68 or 1.0))

  -- 1. Sunken elliptical sand funnel bed
  useRadGrad(cx, cy, 8, cx, cy, r * 1.04, QUICKSAND_FUNNEL_STOPS)
  vg.fillEllipse(cx, cy, r * 1.04, ry * 1.04, 0, 36)
  vg.setFillGradient(nil)

  -- 2. Outer soft dashed sand rim (no heavy railroad border!)
  vg.setStrokeColor("#241208", 0.40)
  vg.setLineWidth(2.6)
  vg.setLineDash(DASH_QUICKSAND_RING)
  strokeCleanEllipse(cx, cy, r, ry, 40)
  vg.setStrokeColor(isP2 and "#44f05c" or "#e8c588", 0.56)
  vg.setLineWidth(1.4)
  strokeCleanEllipse(cx, cy, r, ry, 40)
  vg.setLineDash(nil)

  -- 3. Three contracting inward suction rings (250 -> 28)
  for ringIdx = 0, 2 do
    local u = ((fc * 0.022) + ringIdx / 3) % 1
    local curR = r - (r - 28) * u
    local curRy = curR * 0.68
    local ringA = sin(u * PI) * 0.52
    vg.setStrokeColor("#241208", ringA * 0.48)
    vg.setLineWidth(2.2)
    strokeCleanEllipse(cx, cy, curR, curRy, 34)
    vg.setStrokeColor((ringIdx == 0 and isP2) and "#44f05c" or "#e8c588", ringA)
    vg.setLineWidth(1.3)
    strokeCleanEllipse(cx, cy, curR, curRy, 34)
  end

  -- 4. Five organic logarithmic sand spiral arms converging smoothly into the mouth
  local armAlpha = 0.58 + 0.28 * climaxT
  for arm = 0, 4 do
    local baseAng = spin + arm * (TAU / 5)
    vg.beginPath()
    for step = 0, 14 do
      local u = step / 14
      local sr = r * (0.94 - u * 0.80)
      local sa = baseAng + u * (2.25 + climaxT * 0.35)
      local sx = cx + cos(sa) * sr
      local sy = cy + sin(sa) * sr * 0.68
      if step == 0 then vg.moveTo(sx, sy) else vg.lineTo(sx, sy) end
    end
    vg.setStrokeColor("#241208", 0.46 + 0.14 * climaxT)
    vg.setLineWidth(3.6 + 0.8 * climaxT)
    vg.stroke()
    local armCol
    if isP2 and (arm % 2 == 0 or climaxT > 0.45) then
      armCol = (climaxT > 0.55 and arm % 2 == 0) and "#c8ffcb" or "#44f05c"
    else
      armCol = (climaxT > 0.65 and arm % 2 == 0) and "#fff4c6" or "#e8c588"
    end
    vg.setStrokeColor(armCol, armAlpha)
    vg.setLineWidth(1.7 + 0.6 * climaxT)
    vg.stroke()
  end

  -- 5. Central bite danger ring (r = 95) escalating to bright mint/ivory near climax
  local hotClimax = (prog > 0.78)
  local biteCol = hotClimax and (isP2 and "#c8ffcb" or "#fff6cc") or accentHex
  local bitePulse = 0.74 + 0.26 * sin(fc * (hotClimax and 0.38 or 0.16))
  vg.setStrokeColor("#140b07", 0.90)
  vg.setLineWidth(hotClimax and 5.2 or 4.2)
  strokeCleanEllipse(cx, cy, biteR, biteRy, 32)
  vg.setStrokeColor(biteCol, bitePulse * 0.94)
  vg.setLineWidth(hotClimax and 2.8 or 2.1)
  strokeCleanEllipse(cx, cy, biteR, biteRy, 32)

  -- 6. Sixteen elongated sand/dust currents accelerating in logarithmic spiral into the throat
  local streamCount = simpleEffects and 10 or 16
  local streamSpeed = 0.024 + climaxT * 0.015
  local spiralTwist = 2.55 + climaxT * 0.55
  vg.setLineCap("round")
  vg.setLineJoin("round")
  for g = 1, streamCount do
    local rawU = ((fc * streamSpeed) + (g / streamCount)) % 1.0
    local u0 = rawU * (0.55 + 0.45 * rawU)
    local rawU2 = min(0.985, rawU + 0.14 + climaxT * 0.06)
    local u2 = rawU2 * (0.55 + 0.45 * rawU2)
    local u1 = (u0 + u2) * 0.5
    local env = sin(rawU * PI)
    if env > 0.05 and u2 > u0 + 0.01 then
      local baseA = spin * 1.45 + g * (TAU / streamCount)
      local r0 = r * (0.96 - u0 * 0.86)
      local r1 = r * (0.96 - u1 * 0.86)
      local r2 = r * (0.96 - u2 * 0.86)
      local a0 = baseA + u0 * spiralTwist
      local a1 = baseA + u1 * spiralTwist
      local a2 = baseA + u2 * spiralTwist
      local x0, y0 = cx + cos(a0) * r0, cy + sin(a0) * r0 * 0.68
      local x1, y1 = cx + cos(a1) * r1, cy + sin(a1) * r1 * 0.68
      local x2, y2 = cx + cos(a2) * r2, cy + sin(a2) * r2 * 0.68
      local isEm = isP2 and ((climaxT > 0.30) and (g % 2 == 0) or (g % 3 == 0))
      local sCol = isEm and ((climaxT > 0.55 and g % 4 == 0) and "#c8ffcb" or "#44f05c")
        or ((g % 2 == 0) and "#f0d5a0" or "#bd8d4f")
      local sA = min(1.0, env * (0.78 + 0.28 * climaxT))
      vg.beginPath()
      vg.moveTo(x0, y0)
      vg.lineTo(x1, y1)
      vg.lineTo(x2, y2)
      vg.setStrokeColor("#1c0f08", sA * 0.42)
      vg.setLineWidth(3.3 + 0.8 * climaxT)
      vg.stroke()
      vg.setStrokeColor(sCol, sA)
      vg.setLineWidth(1.65 + 0.55 * climaxT)
      vg.stroke()
      vg.setFillColor(isEm and "#c8ffcb" or "#fff4c6", sA * 0.90)
      vg.fillCircle(x2, y2, (g % 2 == 0) and 2.1 or 1.6, 5)
    end
  end

  -- 7. Clean Gothic-Ink stagger break bar (0..8% maxHp damage window) at y + 72
  local bw, bh = 132, 9
  local bx, by = cx - bw * 0.5, cy + 72
  vg.setFillColor("#140b07", 0.92)
  vg.roundRect("fill", bx - 2, by - 2, bw + 4, bh + 4, 3)
  vg.setFillColor("#2b180e", 0.95)
  vg.fillRect(bx, by, bw, bh)
  if bProg > 0.005 then
    local fw = max(2, bw * bProg)
    vg.setFillColor(bProg > 0.78 and "#fff8d6" or "#ffcf66", 0.96)
    vg.fillRect(bx, by, fw, bh)
    vg.setFillColor("#ffffff", 0.45)
    vg.fillRect(bx, by, fw, 2.5)
  end
  vg.setStrokeColor("#140b07", 0.95)
  vg.setLineWidth(1.5)
  for seg = 1, 3 do
    local dx = bx + (bw * seg) * 0.25
    vg.beginPath(); vg.moveTo(dx, by); vg.lineTo(dx, by + bh); vg.stroke()
  end
  vg.setStrokeColor(bProg > 0.78 and "#fff8d6" or "#d4a656", 0.90)
  vg.setLineWidth(1.3)
  vg.roundRect("line", bx - 1, by - 1, bw + 2, bh + 2, 2.5)

  vg.pop()
  vg.reset()
  love.graphics.setColor(1, 1, 1, 1)
end

local function drawApophisDesertCataclysm(boss, cat, fc, projAlpha)
  if not cat or not cat.active then return end
  local cx, cy = cat.cx or 0, cat.cy or 0
  local r = cat.radius or 400
  local safeR = max(10, r - 14)
  local alpha = min(1, max(0, cat.alpha or 1)) * projAlpha
  if alpha <= 0.01 then return end
  local phase = cat.stormPhase or (fc * 0.045)
  local simpleEffects = graphicsQuality.isPerformance()
  local ringSegs = simpleEffects and 32 or 48

  vg.reset()
  vg.push()
  vg.setAlpha(alpha)
  vg.setLineCap("round")
  vg.setLineJoin("round")

  -- 1. Dense peripheral storm darkening outside safe radius (r..r+420)
  useRadGrad(cx, cy, r * 0.40, cx, cy, r + 420, CATACLYSM_STORM_STOPS)
  vg.fillEllipse(cx, cy, r + 420, r + 420, 0, ringSegs)
  vg.setFillGradient(nil)

  -- 2. Three counter-rotating dust storm wall layers
  -- Layer 0: Outer dark sand wall (clockwise)
  local c0 = simpleEffects and 7 or 12
  for b = 0, c0 - 1 do
    local a0 = phase * 0.72 + b * (TAU / c0)
    local rOff = r + 22 + (b % 3) * 18
    local span = 0.82
    vg.beginPath()
    for step = 0, 7 do
      local u = step / 7
      local a = a0 + u * span
      local rr = rOff + sin(u * PI) * 14
      local px = cx + cos(a) * rr
      local py = cy + sin(a) * rr
      if step == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.setStrokeColor("#221208", 0.58)
    vg.setLineWidth(22.0)
    vg.stroke()
    vg.setStrokeColor("#3b2010", 0.48)
    vg.setLineWidth(11.0)
    vg.stroke()
  end

  -- Layer 1: Mid ochre swirling ribbons (counter-clockwise)
  local c1 = simpleEffects and 6 or 11
  for b = 0, c1 - 1 do
    local a0 = -phase * 1.18 + b * (TAU / c1) + 0.34
    local rOff = r + 4 + (b % 3) * 12
    local span = 0.60
    vg.beginPath()
    for step = 0, 6 do
      local u = step / 6
      local a = a0 + u * span
      local rr = rOff + sin(u * PI) * 10 + (u - 0.5) * 6
      local px = cx + cos(a) * rr
      local py = cy + sin(a) * rr
      if step == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.setStrokeColor("#221208", 0.42)
    vg.setLineWidth(6.0)
    vg.stroke()
    vg.setStrokeColor((b % 2 == 0) and "#bd8d4f" or "#8c6135", 0.72)
    vg.setLineWidth(3.6)
    vg.stroke()
    if b % 2 == 0 then
      vg.setStrokeColor("#e8c588", 0.54)
      vg.setLineWidth(1.6)
      vg.stroke()
    end
  end

  -- Layer 2: Inner fast electric emerald threads (clockwise)
  local c2 = simpleEffects and 5 or 9
  for b = 0, c2 - 1 do
    local a0 = phase * 1.75 + b * (TAU / c2) + 0.18
    local rOff = r - 2 + (b % 3) * 9
    local span = 0.44
    vg.beginPath()
    for step = 0, 6 do
      local u = step / 6
      local a = a0 + u * span
      local rr = rOff + sin(u * PI) * 8
      local px = cx + cos(a) * rr
      local py = cy + sin(a) * rr
      if step == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.setStrokeColor("#0d3d18", 0.42)
    vg.setLineWidth(3.0)
    vg.stroke()
    vg.setStrokeColor("#44f05c", 0.72)
    vg.setLineWidth(1.6)
    vg.stroke()
    if b % 2 == 0 then
      vg.setStrokeColor("#c8ffcb", 0.58)
      vg.setLineWidth(0.7)
      vg.stroke()
    end
  end

  -- 3. Crisp readable safe-zone rim (r - 14)
  vg.setStrokeColor("#1a0d06", 0.56)
  vg.setLineWidth(3.4)
  strokeCleanEllipse(cx, cy, safeR, safeR, ringSegs)
  vg.setStrokeColor("#e8c588", 0.76)
  vg.setLineWidth(1.6)
  strokeCleanEllipse(cx, cy, safeR, safeR, ringSegs)

  -- 4. Tangent-stretched sandstorm debris particles
  local pCount = simpleEffects and 8 or 18
  for k = 1, pCount do
    local dir = (k % 2 == 0) and 1 or -1
    local a = dir * phase * (1.2 + (k % 3) * 0.22) + k * (TAU / pCount)
    local pr = r - 6 + (k % 4) * 16 + sin(fc * 0.08 + k) * 5
    local px = cx + cos(a) * pr
    local py = cy + sin(a) * pr
    vg.setFillColor((k % 4 == 0) and "#44f05c" or ((k % 2 == 0) and "#f0d5a0" or "#bd8d4f"), 0.84)
    vg.fillEllipse(px, py, (k % 3 == 0) and 4.6 or 3.6, (k % 3 == 0) and 1.8 or 1.4, a + PI * 0.5, 6)
  end

  vg.pop()
  vg.reset()
end

local function drawApophisCataclysmAirFX(boss, cat, fc, projAlpha)
  local hasCat = (cat and cat.active)
  local boltT = boss and (boss.cataclysmBoltTimer or 0) or 0
  if not hasCat and boltT <= 0 then return end
  local simpleEffects = graphicsQuality.isPerformance()

  vg.reset()
  vg.push()
  vg.setLineCap("round")
  vg.setLineJoin("round")

  -- 1. High-speed diagonal dust curtains sweeping inside the cataclysm storm
  if hasCat then
    local stormAlpha = min(1, max(0, cat.alpha or 1)) * projAlpha
    if stormAlpha > 0.01 then
      local cx, cy = cat.cx or 0, cat.cy or 0
      local r = cat.radius or 400
      local gCos, gSin = CATACLYSM_GUST_COS, CATACLYSM_GUST_SIN
      local pX, pY = -gSin, gCos
      local gustCount = simpleEffects and 6 or #CATACLYSM_GUSTS
      for i = 1, gustCount do
        local g = CATACLYSM_GUSTS[i]
        local u = ((fc * g.speed + g.phase) % 1)
        local fade = sin(u * PI)
        local a = g.alpha * fade * stormAlpha
        if a > 0.01 then
          local along = (u * 2 - 1) * (r * 1.04)
          local lat = g.lane * r * 0.86
          local mx = cx + gCos * along + pX * lat
          local my = cy + gSin * along + pY * lat
          local hLen = g.len * 0.5
          local x0, y0 = mx - gCos * hLen, my - gSin * hLen
          local x1, y1 = mx + gCos * hLen, my + gSin * hLen
          if g.emerald then
            vg.setStrokeColor("#44f05c", a)
          else
            vg.setStrokeColor((i % 2 == 0) and "#e8c588" or "#bd8d4f", a)
          end
          vg.setLineWidth(g.thick)
          vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
          if not simpleEffects and (i % 3 == 1) then
            vg.setStrokeColor(g.emerald and "#c8ffcb" or "#fff4d6", a * 0.55)
            vg.setLineWidth(0.85)
            vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
          end
        end
      end
    end
  end

  -- 2. Fractal emerald lightning bolt announcing locked SAND_BOIL_BREACH
  if boltT > 0.01 then
    local bMax = max(1, boss.cataclysmBoltMax or 14)
    local bLife = min(1, max(0, boltT / bMax))
    local bAlpha = (bLife ^ 0.65) * projAlpha
    local tx = boss.cataclysmBoltX or boss.breachX or boss.x or 0
    local ty = boss.cataclysmBoltY or boss.breachY or boss.y or 0
    local seed = boss.cataclysmBoltSeed or 1
    local topX = tx + ((seed % 2 == 0) and 38 or -38)
    local topY = ty - 390
    local flick = floor(fc * 0.5)

    for k = 1, 6 do
      local u = (k - 1) / 5
      local jitter = (k == 1 or k == 6) and 0 or (sin(seed * 7.3 + k * 2.4 + flick * 1.9) * (24 * sin(u * PI)))
      BOLT_X[k] = topX + (tx - topX) * u + jitter
      BOLT_Y[k] = topY + (ty - topY) * u
    end

    -- Short secondary fork off node 3 (~58px)
    local fx0, fy0 = BOLT_X[3], BOLT_Y[3]
    local fSide = (seed % 2 == 0) and -1 or 1
    local fx1, fy1 = fx0 + fSide * 26, fy0 + 28
    local fx2, fy2 = fx0 + fSide * 48, fy0 + 58

    -- Three crisp passes (contained outer green -> neon emerald -> mint core)
    for pass = 1, 3 do
      if pass == 1 then
        vg.setStrokeColor("#18a836", 0.30 * bAlpha)
        vg.setLineWidth(10.5 * (0.45 + 0.55 * bLife))
      elseif pass == 2 then
        vg.setStrokeColor("#44f05c", 0.94 * bAlpha)
        vg.setLineWidth(4.2 * (0.50 + 0.50 * bLife))
      else
        vg.setStrokeColor("#e6ffe8", 0.98 * bAlpha)
        vg.setLineWidth(1.7)
      end
      vg.beginPath()
      vg.moveTo(BOLT_X[1], BOLT_Y[1])
      for k = 2, 6 do vg.lineTo(BOLT_X[k], BOLT_Y[k]) end
      vg.stroke()

      vg.setLineWidth((pass == 1) and 5.2 or ((pass == 2) and 2.3 or 0.95))
      vg.beginPath()
      vg.moveTo(fx0, fy0); vg.lineTo(fx1, fy1); vg.lineTo(fx2, fy2)
      vg.stroke()
    end

    -- Ground strike ring & contact glow at breach center
    local impRx = 18 + (1 - bLife) * 62
    local impRy = impRx * 0.52
    vg.setStrokeColor("#44f05c", 0.72 * bAlpha)
    vg.setLineWidth(2.4 * bLife + 0.8)
    strokeCleanEllipse(tx, ty, impRx, impRy, 24)
    vg.setFillColor("#c8ffcb", 0.55 * bAlpha)
    vg.fillEllipse(tx, ty, 26 * bLife + 4, 13 * bLife + 2, 0, 14)
  end

  vg.pop()
  vg.reset()
end

-- Ground-layer hazards (drawn BEFORE entities)
function M.drawBossTelegraphsForTest(world, frameCount, alphaMul)
  return drawBossTelegraphs(world, frameCount, alphaMul)
end

function M.drawGroundHazards(world, frameCount, cam)
  if not world then return end
  local lg = love.graphics
  local fc = frameCount or 0
  local t = fc * 0.08
  local vLeft, vRight, vTop, vBottom
  if cam and cam.x and cam.camViewW then
    vLeft = cam.x - 100
    vRight = cam.x + cam.camViewW + 100
    vTop = cam.y - 100
    vBottom = cam.y + cam.camViewH + 100
  end

  local puddles = world.acidPuddles or {}
  local puddleCount = #puddles
  if puddleCount > 0 then
    local simpleEffects = graphicsQuality.isPerformance()
    vg.reset()
    ignisUlt.beginResidualFireBatch()
    for i = 1, puddleCount do
      local p = puddles[i]
      local maxR = (p.radius or 35) * (p.isFire and 1.7 or 1) + 5
      if not vLeft or not (p.x < vLeft - maxR or p.x > vRight + maxR or p.y < vTop - maxR or p.y > vBottom + maxR) then
        local maxL = p.maxLife or 220
        local fadeWindow = maxL * 0.50
        local fadeProgress = min(1, max(0, (p.life or 0) / fadeWindow))

        if p.isApophisBile then
          local er = max(4, (p.radius or 44) * (0.35 + 0.65 * fadeProgress))
          local ey = er * 0.72
          local seed = p.seed or ((p.x * 12.9898 + p.y * 78.233) % 100)
          local lobes = APOPHIS_BILE_FX.lobes
          if simpleEffects then
            vg.setFillColor("#0a2d14", 0.78 * fadeProgress)
            vg.fillEllipse(p.x, p.y, er * 0.88, ey * 0.86, sin(seed) * 0.35, 16)
            for li = 1, 2 do
              local lb = lobes[li]
              local la = lb.ang + seed * 0.65
              vg.fillEllipse(
                p.x + cos(la) * er * lb.dist,
                p.y + sin(la) * ey * lb.dist,
                er * lb.rx, ey * lb.ry, lb.rot + seed * 0.25, 12
              )
            end
            vg.setStrokeColor("#156328", 0.82 * fadeProgress)
            vg.setLineWidth(1.4)
            strokeCleanEllipse(p.x, p.y, er * 0.90, ey * 0.88, 16)
          else
            vg.push()
            vg.mulAlpha(fadeProgress)

            -- 1. Irregular soaked dark-sand seepage apron (fades cleanly to alpha=0)
            useRadGrad(p.x, p.y + 2, 4, p.x, p.y + 2, er * 1.32, APOPHIS_BILE_FX.seepStops)
            vg.fillEllipse(p.x, p.y + 2, er * 1.32, ey * 1.24, sin(seed * 0.4) * 0.20, 20)
            for li = 1, 3, 2 do
              local lb = lobes[li]
              local la = lb.ang + seed * 0.72
              local lx = p.x + cos(la) * er * lb.dist * 1.12
              local ly = p.y + sin(la) * ey * lb.dist * 1.12 + 2
              useRadGrad(lx, ly, 2, lx, ly, er * lb.rx * 1.35, APOPHIS_BILE_FX.seepStops)
              vg.fillEllipse(lx, ly, er * lb.rx * 1.35, ey * lb.ry * 1.28, lb.rot + seed * 0.2, 14)
            end
            vg.setFillGradient(nil)

            -- 2A. Dark obsidian-green outer rim (all convex ellipses => tri == 0)
            vg.setFillColor("#051208", 0.90)
            vg.fillEllipse(p.x, p.y, er * 0.86 + 1.8, ey * 0.84 + 1.5, sin(seed) * 0.28, 18)
            for li = 1, #lobes do
              local lb = lobes[li]
              local br = 1.0 + 0.025 * sin(fc * 0.06 + li + seed)
              local la = lb.ang + seed * 0.72
              local lx = p.x + cos(la) * er * lb.dist
              local ly = p.y + sin(la) * ey * lb.dist
              vg.fillEllipse(lx, ly, er * lb.rx * br + 1.8, ey * lb.ry * br + 1.5, lb.rot + seed * 0.22, 14)
            end

            -- 2B. Deep viscous obsidian-green body fill
            useRadGrad(p.x - er * 0.14, p.y - ey * 0.10, 3, p.x, p.y, er * 0.94, APOPHIS_BILE_FX.bodyStops)
            vg.fillEllipse(p.x, p.y, er * 0.86, ey * 0.84, sin(seed) * 0.28, 18)
            vg.setFillGradient(nil)
            for li = 1, #lobes do
              local lb = lobes[li]
              local br = 1.0 + 0.025 * sin(fc * 0.06 + li + seed)
              local la = lb.ang + seed * 0.72
              local lx = p.x + cos(la) * er * lb.dist
              local ly = p.y + sin(la) * ey * lb.dist
              vg.setFillColor((li % 2 == 0) and "#0a2d14" or "#0e431c", 0.92)
              vg.fillEllipse(lx, ly, er * lb.rx * br, ey * lb.ry * br, lb.rot + seed * 0.22, 14)
            end

            -- 2C. Asymmetric mid-depth viscous pockets (#115c24, no flat neon wash)
            vg.setFillColor("#115c24", 0.68)
            vg.fillEllipse(p.x - er * 0.20, p.y - ey * 0.12, er * 0.48, ey * 0.34, -0.32 + sin(seed) * 0.25, 14)
            vg.fillEllipse(p.x + er * 0.22, p.y + ey * 0.14, er * 0.34, ey * 0.24,  0.42 - sin(seed) * 0.20, 12)

            -- 3. Fine internal emerald veins & crisp specular filaments (restrained luminous budget)
            vg.setLineCap("round")
            vg.setLineJoin("round")
            local vAng = seed * 0.55
            local vca, vsa = cos(vAng), sin(vAng)
            vg.setStrokeColor("#2cd646", 0.56)
            vg.setLineWidth(1.35)
            vg.beginPath()
            vg.moveTo(p.x - vca * er * 0.48, p.y - vsa * ey * 0.36)
            vg.lineTo(p.x - vca * er * 0.16 + vsa * ey * 0.14, p.y - vsa * ey * 0.14 - vca * er * 0.08)
            vg.lineTo(p.x + vca * er * 0.18 - vsa * ey * 0.10, p.y + vsa * ey * 0.12 + vca * er * 0.06)
            vg.lineTo(p.x + vca * er * 0.46, p.y + vsa * ey * 0.32)
            vg.stroke()

            vg.beginPath()
            vg.moveTo(p.x - vca * er * 0.10 + vsa * ey * 0.42, p.y - vsa * ey * 0.22 - vca * ey * 0.30)
            vg.lineTo(p.x + vsa * ey * 0.18, p.y - vca * ey * 0.10)
            vg.lineTo(p.x + vca * er * 0.22 - vsa * ey * 0.28, p.y + vsa * ey * 0.24 + vca * ey * 0.18)
            vg.stroke()

            -- Upper-left specular meniscus filaments
            vg.setStrokeColor("#44f05c", 0.68)
            vg.setLineWidth(1.15)
            vg.beginPath()
            vg.moveTo(p.x - er * 0.46, p.y - ey * 0.14)
            vg.lineTo(p.x - er * 0.32, p.y - ey * 0.34)
            vg.lineTo(p.x - er * 0.10, p.y - ey * 0.42)
            vg.stroke()

            vg.setStrokeColor("#c8ffcb", 0.72)
            vg.setLineWidth(0.70)
            vg.beginPath()
            vg.moveTo(p.x - er * 0.40, p.y - ey * 0.20)
            vg.lineTo(p.x - er * 0.22, p.y - ey * 0.36)
            vg.stroke()

            -- 4. Four small varied bursting blisters
            local bubbles = APOPHIS_BILE_FX.bubbles
            for b = 1, #bubbles do
              local bb = bubbles[b]
              local bPhase = ((fc * bb.rate + bb.phase + seed * 0.04) % 1)
              local bAng = bb.ang + seed * 0.85
              local bx = p.x + cos(bAng) * er * bb.dist
              local by = p.y + sin(bAng) * ey * bb.dist
              local br = max(1.1, min(2.3, (bb.rMin + sin(bPhase * PI) * bb.rAmp) * (0.60 + 0.40 * fadeProgress)))
              vg.setFillColor("#051408", 0.90)
              vg.fillCircle(bx, by, br + 0.7, 7)
              vg.setFillColor("#126928", 0.92 * (1 - bPhase * 0.25))
              vg.fillCircle(bx, by, br, 7)
              vg.setStrokeColor(bPhase > 0.80 and "#c8ffcb" or "#44f05c", 0.82 * (1 - bPhase * 0.22))
              vg.setLineWidth(0.75)
              vg.beginPath()
              vg.moveTo(bx - br * 0.60, by - br * 0.18)
              vg.lineTo(bx - br * 0.18, by - br * 0.62)
              vg.lineTo(bx + br * 0.35, by - br * 0.48)
              vg.stroke()
            end

            -- 5. Three irregular satellite splash droplets along damp edge
            local drops = APOPHIS_BILE_FX.droplets
            for d = 1, #drops do
              local dp = drops[d]
              local da = dp.ang + seed * 0.78
              local dx = p.x + cos(da) * er * dp.dist
              local dy = p.y + sin(da) * ey * dp.dist
              local dr = dp.r
              vg.setFillColor("#051208", 0.88)
              vg.fillCircle(dx, dy, dr + 0.7, 7)
              vg.setFillColor("#0a2d14", 0.92)
              vg.fillCircle(dx, dy, dr, 7)
              vg.setFillColor("#44f05c", 0.76)
              vg.fillCircle(dx - dr * 0.28, dy - dr * 0.28, max(0.8, min(1.1, dr * 0.38)), 5)
            end
            vg.pop()
          end
        elseif (p.isMonolithLava or (p.isFire and p.isEnemy)) and not p.isIgnisStep then
          local lfx = APOPHIS_BILE_FX.monolithLava
          local er = max(4, (p.radius or 34) * (0.38 + 0.62 * fadeProgress))
          local ey = er * 0.72
          local seed = p.seed or ((p.x * 12.9898 + p.y * 78.233) % 100)
          local lobes = lfx.lobes
          if simpleEffects then
            vg.setFillColor("#241016", 0.84 * fadeProgress)
            vg.fillEllipse(p.x, p.y, er * 0.90, ey * 0.88, sin(seed) * 0.28, 16)
            for li = 1, 2 do
              local lb = lobes[li]
              local la = lb.ang + seed * 0.65
              vg.fillEllipse(
                p.x + cos(la) * er * lb.dist,
                p.y + sin(la) * ey * lb.dist,
                er * lb.rx, ey * lb.ry, lb.rot + seed * 0.25, 12
              )
            end
            vg.setFillColor("#b83a14", 0.72 * fadeProgress)
            vg.fillEllipse(p.x, p.y, er * 0.66, ey * 0.62, sin(seed) * 0.22, 12)
            vg.setFillColor("#ff7a24", 0.56 * fadeProgress)
            vg.fillEllipse(p.x - er * 0.14, p.y - ey * 0.08, er * 0.34, ey * 0.26, -0.25, 10)
            vg.setStrokeColor("#12090d", 0.88 * fadeProgress)
            vg.setLineWidth(1.5)
            strokeCleanEllipse(p.x, p.y, er * 0.92, ey * 0.90, 14)
            vg.setStrokeColor("#ff9436", 0.78 * fadeProgress)
            vg.setLineWidth(1.25)
            vg.beginPath()
            vg.moveTo(p.x - er * 0.44, p.y + ey * 0.06)
            vg.lineTo(p.x - er * 0.12, p.y - ey * 0.14)
            vg.lineTo(p.x + er * 0.14, p.y + ey * 0.08)
            vg.lineTo(p.x + er * 0.42, p.y - ey * 0.06)
            vg.stroke()
          else
            vg.push()
            vg.mulAlpha(fadeProgress)

            -- 1. 2.5D elliptical heat scorch bed on basalt hex floor
            useRadGrad(p.x, p.y + 2, 4, p.x, p.y + 2, er * 1.34, lfx.scorchStops)
            vg.fillEllipse(p.x, p.y + 2, er * 1.34, ey * 1.24, sin(seed * 0.4) * 0.18, 16)
            vg.setFillGradient(nil)

            -- 2. Dark obsidian-plum slag crust rim + 4 asymmetric breathing lobes
            vg.setFillColor("#12090d", 0.92)
            vg.fillEllipse(p.x, p.y, er * 0.88 + 2.0, ey * 0.86 + 1.6, sin(seed) * 0.26, 16)
            for li = 1, #lobes do
              local lb = lobes[li]
              local br = 1.0 + 0.025 * sin(fc * 0.065 + li + seed)
              local la = lb.ang + seed * 0.72
              local lx = p.x + cos(la) * er * lb.dist
              local ly = p.y + sin(la) * ey * lb.dist
              vg.fillEllipse(lx, ly, er * lb.rx * br + 1.9, ey * lb.ry * br + 1.6, lb.rot + seed * 0.22, 12)
            end

            -- 3. Viscous magma body fill + 2 glowing shifted heat pockets
            useRadGrad(p.x - er * 0.10, p.y - ey * 0.08, 2, p.x, p.y, er * 0.94, lfx.bodyStops)
            vg.fillEllipse(p.x, p.y, er * 0.88, ey * 0.86, sin(seed) * 0.26, 16)
            vg.setFillGradient(nil)
            for li = 1, #lobes do
              local lb = lobes[li]
              local br = 1.0 + 0.025 * sin(fc * 0.065 + li + seed)
              local la = lb.ang + seed * 0.72
              local lx = p.x + cos(la) * er * lb.dist
              local ly = p.y + sin(la) * ey * lb.dist
              vg.setFillColor((li % 2 == 0) and "#5c1612" or "#8c2614", 0.90)
              vg.fillEllipse(lx, ly, er * lb.rx * br, ey * lb.ry * br, lb.rot + seed * 0.22, 12)
            end

            local hpulse = 0.82 + 0.18 * sin(fc * 0.10 + seed)
            vg.setFillColor("#e85d16", 0.68 * hpulse)
            vg.fillEllipse(p.x - er * 0.18, p.y - ey * 0.10, er * 0.44, ey * 0.30, -0.28 + sin(seed) * 0.22, 12)
            vg.setFillColor("#ffbe55", 0.52 * hpulse)
            vg.fillEllipse(p.x + er * 0.18, p.y + ey * 0.12, er * 0.28, ey * 0.20, 0.36 - sin(seed) * 0.18, 10)

            -- Cooled basalt crust chips resting on outer rim
            local chips = lfx.crustChips
            for ci = 1, #chips do
              local ch = chips[ci]
              local ca = ch.ang + seed * 0.62
              local cx = p.x + cos(ca) * er * ch.dist
              local cy = p.y + sin(ca) * ey * ch.dist
              vg.setFillColor("#24171d", 0.94)
              vg.fillEllipse(cx, cy, ch.rx, ch.ry, ch.rot + seed * 0.2, 7)
              vg.setStrokeColor("#0c0912", 0.90)
              vg.setLineWidth(1.0)
              strokeCleanEllipse(cx, cy, ch.rx, ch.ry, 7)
            end

            -- 4. Two sinuous contained incandescent magma veins + fine core meniscus
            vg.setLineCap("round")
            vg.setLineJoin("round")
            local vAng = seed * 0.52
            local vca, vsa = cos(vAng), sin(vAng)
            vg.setStrokeColor("#ff9436", 0.72 * hpulse)
            vg.setLineWidth(1.55)
            vg.beginPath()
            vg.moveTo(p.x - vca * er * 0.50, p.y - vsa * ey * 0.36)
            vg.lineTo(p.x - vca * er * 0.16 + vsa * ey * 0.15, p.y - vsa * ey * 0.14 - vca * er * 0.08)
            vg.lineTo(p.x + vca * er * 0.18 - vsa * ey * 0.12, p.y + vsa * ey * 0.12 + vca * er * 0.06)
            vg.lineTo(p.x + vca * er * 0.46, p.y + vsa * ey * 0.30)
            vg.stroke()

            vg.beginPath()
            vg.moveTo(p.x - vca * er * 0.08 + vsa * ey * 0.40, p.y - vsa * ey * 0.22 - vca * ey * 0.28)
            vg.lineTo(p.x + vsa * ey * 0.16, p.y - vca * ey * 0.10)
            vg.lineTo(p.x + vca * er * 0.24 - vsa * ey * 0.26, p.y + vsa * ey * 0.22 + vca * ey * 0.16)
            vg.stroke()

            vg.setStrokeColor("#fff3cc", 0.78 * hpulse)
            vg.setLineWidth(0.75)
            vg.beginPath()
            vg.moveTo(p.x - vca * er * 0.32, p.y - vsa * ey * 0.22)
            vg.lineTo(p.x - vca * er * 0.08 + vsa * ey * 0.10, p.y - vsa * ey * 0.08)
            vg.lineTo(p.x + vca * er * 0.18, p.y + vsa * ey * 0.10)
            vg.stroke()

            -- 5. Three bursting magma bubbles, 3 slag edge droplets & 3 rising ember pips
            local bubbles = lfx.bubbles
            for b = 1, #bubbles do
              local bb = bubbles[b]
              local bPhase = ((fc * bb.rate + bb.phase + seed * 0.04) % 1)
              local bAng = bb.ang + seed * 0.85
              local bx = p.x + cos(bAng) * er * bb.dist
              local by = p.y + sin(bAng) * ey * bb.dist
              local br = max(1.2, min(2.6, (bb.rMin + sin(bPhase * PI) * bb.rAmp) * (0.65 + 0.35 * fadeProgress)))
              vg.setFillColor("#1a090c", 0.90)
              vg.fillCircle(bx, by, br + 0.8, 7)
              vg.setFillColor("#c83e12", 0.92 * (1 - bPhase * 0.22))
              vg.fillCircle(bx, by, br, 7)
              vg.setStrokeColor(bPhase > 0.76 and "#fff3cc" or "#ffb84d", 0.86 * (1 - bPhase * 0.22))
              vg.setLineWidth(0.8)
              vg.beginPath()
              vg.moveTo(bx - br * 0.58, by - br * 0.18)
              vg.lineTo(bx - br * 0.16, by - br * 0.62)
              vg.lineTo(bx + br * 0.36, by - br * 0.44)
              vg.stroke()
            end

            local drops = lfx.droplets
            for d = 1, #drops do
              local dp = drops[d]
              local da = dp.ang + seed * 0.78
              local dx = p.x + cos(da) * er * dp.dist
              local dy = p.y + sin(da) * ey * dp.dist
              local dr = dp.r
              vg.setFillColor("#12090d", 0.90)
              vg.fillCircle(dx, dy, dr + 0.7, 7)
              vg.setFillColor("#3c1714", 0.94)
              vg.fillCircle(dx, dy, dr, 7)
              vg.setFillColor("#ff9436", 0.72)
              vg.fillCircle(dx - dr * 0.25, dy - dr * 0.25, max(0.8, min(1.2, dr * 0.40)), 5)
            end

            for em = 1, 3 do
              local ep = ((fc * 0.022 + seed * 0.13 + (em - 1) * 0.333) % 1.0)
              local exOff = (em - 2) * er * 0.28 + sin(ep * TAU + em + seed) * 3.0
              local eyOff = -ep * 13.5
              local ea = sin(ep * PI) * 0.82
              if ea > 0.05 then
                vg.setFillColor(em == 2 and "#fff3cc" or "#ffb84d", ea)
                vg.fillCircle(p.x + exOff, p.y + eyOff, (em == 2) and 1.4 or 1.1, 5)
              end
            end

            vg.pop()
          end
        elseif p.isEnemy and not p.isFire and not p.isCaustic then
          local cr, cg, cb = hexToRgb(p.color or "#ff5252")
          local er = max(2, (p.radius or 45) * (0.25 + 0.75 * fadeProgress))
          vg.setFillColor({ cr, cg, cb, 0.30 * fadeProgress })
          vg.fillCircle(p.x, p.y, er)
          vg.setStrokeColor({ cr, cg, cb, 0.72 * fadeProgress })
          vg.setLineWidth(1.8)
          vg.strokeCircle(p.x, p.y, er * (0.94 + sin(t + i) * 0.04))
        elseif simpleEffects then
          local fCol = p.isAlchemist and (p.isEvolved and "#a29bfe" or "#8e44ad") or (p.isFire and "#d35400" or "#2ecc71")
          local sCol = p.isAlchemist and (p.isEvolved and "#d6a2e8" or "#9b59b6") or (p.isFire and "#f39c12" or "#27ae60")
          local fillA = (p.isAlchemist and 0.28 or (p.isFire and 0.45 or 0.60)) * fadeProgress
          local strokeA = max(0.25, fadeProgress)
          local rr = max(2, p.radius or 24)
          vg.setFillColor(fCol, fillA)
          vg.fillCircle(p.x, p.y, rr)
          vg.setStrokeColor(sCol, strokeA)
          vg.setLineWidth(1.8)
          vg.strokeCircle(p.x, p.y, rr)
        else
          local shrinkFactor = 0.25 + 0.75 * fadeProgress
          local pulse = sin(fc * 0.14 + (i - 1)) * 2
          local r = max(2, ((p.radius or 35) + pulse) * shrinkFactor)

          if p.isFire then
            if p.isIgnisStep then
              ignisUlt.drawIgnisResidualFire(p.x, p.y, r, fadeProgress, fc)
            else
              local fireShrink = 0.35 + 0.65 * fadeProgress
              local baseR = max(6, (p.radius or 38) * fireShrink)
              local fireAlpha = min(1, fadeProgress * 1.15)
              local seed = (p.x * 12.9898 + p.y * 78.233) % 1000

              -- A. Ambient Heat Glow pre-rendered sprite
              local glowR = baseR * 1.7
              local glowScale = (glowR * 2) / 128
              lg.setShader()
              lg.setBlendMode("alpha", "premultiplied")
              lg.setColor(fireAlpha, fireAlpha, fireAlpha, fireAlpha)
              lg.draw(getHeatGlowCanvas(), p.x - glowR, p.y - glowR, 0, glowScale, glowScale)
              lg.setBlendMode("alpha", "alphamultiply")

              vg.push()
              vg.translate(p.x, p.y)
              vg.setAlpha(fireAlpha)

              -- B. 2.5D organic magma bed (8 vertices)
              vg.beginPath()
              for pt = 0, 7 do
                local angle = (pt / 8) * TAU
                local radiusVar = baseR * (0.82 + 0.22 * sin(angle * 3 + seed + fc * 0.04))
                local px = cos(angle) * radiusVar
                local py = sin(angle) * radiusVar * 0.72
                if pt == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
              end
              vg.closePath()
              vg.setFillGradient(getMagmaGrad(baseR))
              vg.fill()
              vg.setFillGradient(nil)
              vg.setStrokeColor("#e74c3c")
              vg.setLineWidth(1.6)
              vg.stroke()

              -- C. Pulsating thermal fissure inside magma bed
              local fissurePulse = sin(fc * 0.18 + seed) * 0.2 + 0.8
              vg.setStrokeColor({ 1, 240 / 255, 160 / 255, 0.75 * fissurePulse })
              vg.setLineWidth(1.4)
              vg.beginPath()
              vg.moveTo(-baseR * 0.5, baseR * 0.1)
              vg.lineTo(0, -baseR * 0.15)
              vg.lineTo(baseR * 0.45, baseR * 0.12)
              vg.stroke()

              -- D. Living 3-layer flame tongues
              local flameCount = puddleCount > 6 and 2 or 4
              for f = 0, flameCount - 1 do
                local fSeed = seed + f * 47
                local fBaseX = ((f - (flameCount - 1) * 0.5) / (flameCount * 0.5)) * (baseR * 0.65)
                local fBaseY = sin(fSeed) * (baseR * 0.25)
                local fWave = sin(fc * 0.32 + fSeed * 0.5)
                local fHeight = (baseR * 0.95 + fWave * (baseR * 0.35)) * fireShrink
                local fSway = sin(fc * 0.22 + fSeed) * (baseR * 0.22)
                local fWidth = (baseR * 0.38 + fWave * (baseR * 0.08)) * fireShrink
                local tipX = fBaseX + fSway
                local tipY = fBaseY - fHeight

                vg.setFillColor((f % 2 == 0) and "#e74c3c" or "#c0392b")
                vg.beginPath()
                vg.moveTo(fBaseX - fWidth, fBaseY)
                vg.quadraticCurveTo(fBaseX - fWidth * 0.7, fBaseY - fHeight * 0.45, tipX, tipY)
                vg.quadraticCurveTo(fBaseX + fWidth * 0.7, fBaseY - fHeight * 0.45, fBaseX + fWidth, fBaseY)
                vg.closePath()
                vg.fill()

                vg.setFillColor("#f39c12")
                vg.beginPath()
                vg.moveTo(fBaseX - fWidth * 0.65, fBaseY)
                vg.quadraticCurveTo(fBaseX - fWidth * 0.45, fBaseY - fHeight * 0.4, tipX * 0.95 + fBaseX * 0.05, tipY + fHeight * 0.15)
                vg.quadraticCurveTo(fBaseX + fWidth * 0.45, fBaseY - fHeight * 0.4, fBaseX + fWidth * 0.65, fBaseY)
                vg.closePath()
                vg.fill()

                vg.setFillColor("#fff176")
                vg.beginPath()
                vg.moveTo(fBaseX - fWidth * 0.35, fBaseY)
                vg.quadraticCurveTo(fBaseX - fWidth * 0.2, fBaseY - fHeight * 0.35, tipX * 0.9 + fBaseX * 0.1, tipY + fHeight * 0.35)
                vg.quadraticCurveTo(fBaseX + fWidth * 0.2, fBaseY - fHeight * 0.35, fBaseX + fWidth * 0.35, fBaseY)
                vg.closePath()
                vg.fill()
              end

              -- E. Rising glowing embers
              local emberCount = puddleCount > 6 and 2 or 5
              for emb = 0, emberCount - 1 do
                local embSeed = seed + emb * 83
                local cycle = ((fc * 0.6 + embSeed * 7) % 36) / 36
                local embAlpha = (1 - cycle) * (cycle > 0.1 and 1 or cycle * 10)
                local embDist = cycle * (baseR * 1.55)
                local embSway = sin(fc * 0.14 + embSeed + cycle * 4) * (baseR * 0.35)
                local embX = ((embSeed % 17) - 8) * (baseR * 0.08) + embSway
                local embY = -embDist
                local embSize = max(0.8, (2.4 - cycle * 1.5) * fireShrink)
                if emb % 2 == 0 then
                  vg.setFillColor({ 1, 235 / 255, 120 / 255, embAlpha })
                else
                  vg.setFillColor({ 243 / 255, 156 / 255, 18 / 255, embAlpha })
                end
                vg.fillCircle(embX, embY, embSize)
              end

              vg.pop()
            end
          else
            local baseAlpha = p.isAlchemist and 0.28 or 0.60
            vg.push()
            vg.setAlpha(baseAlpha * fadeProgress)

            if p.isAlchemist then
              vg.setFillColor(p.isEvolved and "#a29bfe" or "#8e44ad")
              vg.setStrokeColor(p.isEvolved and "#d6a2e8" or "#9b59b6")
            elseif p.isEvolved then
              vg.setFillColor("#00cec9")
              vg.setStrokeColor("#81ecec")
            else
              vg.setFillColor("#2ecc71")
              vg.setStrokeColor("#27ae60")
            end

            vg.beginPath()
            vg.arc(p.x, p.y, r, 0, TAU, false, 28)
            vg.closePath()
            vg.fill()
            vg.setLineWidth(1.8)
            vg.stroke()

            -- Effervescent bubbles
            local bubbleCount = p.isEvolved and 3 or 2
            vg.setFillColor(p.isAlchemist and (p.isEvolved and "#e056fd" or "#d6a2e8") or (p.isEvolved and "#e0ffff" or "#a8e6cf"))
            for b = 0, bubbleCount - 1 do
              local bAng = fc * 0.08 + (b * PI) + (i - 1)
              local bDist = r * 0.52
              local bx = p.x + cos(bAng) * bDist
              local by = p.y + sin(bAng) * bDist
              local br = max(0.6, (2.0 + sin(fc * 0.2 + b)) * shrinkFactor)
              vg.fillCircle(bx, by, br, 12)
            end

            -- Inner caustic violet ring on Valéria's puddles
            if p.isAlchemist then
              vg.setStrokeColor(p.isEvolved and "rgba(214, 162, 232, 0.70)" or "rgba(155, 89, 182, 0.70)")
              vg.setLineWidth(1.2)
              vg.strokeCircle(p.x, p.y, max(1, r * 0.78), 26)
            end

            vg.pop()
          end
        end
      end
    end
    ignisUlt.flushResidualFireBatch()
    vg.reset()
    lg.setShader()
    lg.setColor(1, 1, 1, 1)
  end

  local areas = world.persistentAreas or {}
  for i = 1, #areas do
    local a = areas[i]
    local frac = min(1, max(0, (a.life or 1) / max(1, a.maxLife or 180)))
    local r = a.radius or 52
    if a.kind == "FROST" then
      lg.setColor(0.45, 0.82, 1.0, 0.25 * frac); lg.circle("fill", a.x, a.y, r)
      lg.setColor(0.75, 0.94, 1.0, 0.65 * frac); lg.setLineWidth(2); lg.circle("line", a.x, a.y, r)
    else
      lg.setColor(0.58, 0.25, 0.88, 0.28 * frac); lg.circle("fill", a.x, a.y, r)
      lg.setColor(0.82, 0.50, 1.0, 0.68 * frac); lg.setLineWidth(2); lg.circle("line", a.x, a.y, r)
    end
  end

  local projAlpha = deathAnimation.getProjectileFadeAlpha(world)
  if projAlpha > 0.001 then
    local zones = world.telegraphZones or {}
    for i = 1, #zones do
      local z = zones[i]
      local zx, zy = z.x, z.y
      if z.followOwner and z.owner and not z.owner.dead then
        zx = z.owner.x or zx
        zy = z.owner.y or zy
      end
      local prog = min(1, max(0, (z.timer or 0) / max(1, z.duration or 45)))
      local cr, cg, cb = hexToRgb(z.color or "#ff4757")
      local r = z.radius or 55
      lg.setColor(cr, cg, cb, 0.16 * projAlpha); lg.circle("fill", zx, zy, r)
      lg.setColor(cr, cg, cb, (0.32 + prog * 0.38) * projAlpha); lg.circle("fill", zx, zy, r * prog)
      lg.setColor(cr, cg, cb, 0.92 * projAlpha); lg.setLineWidth(2.4); lg.circle("line", zx, zy, r)
    end

    drawBossTelegraphs(world, frameCount, projAlpha)
    drawBossShockwaves(world, frameCount, projAlpha)

    -- Apófis (Boss 5) ground funnel & peripheral storm ring
    local ab = world.currentBoss
    if ab and ab.bossId == 5 and not ab.dead then
      if ab.desertCataclysm and ab.desertCataclysm.active then
        drawApophisDesertCataclysm(ab, ab.desertCataclysm, frameCount or 0, projAlpha)
      end
      if ab.quicksandMaw and ab.quicksandMaw.active then
        drawApophisQuicksandMaw(ab, ab.quicksandMaw, frameCount or 0, projAlpha)
      end
    end

    -- Ground landing indicators & shadows for Apófis BILE_LOB parabolic globs
    local bps = world.bossProjectiles
    if bps and #bps > 0 then
      vg.reset()
      vg.push()
      vg.setAlpha(projAlpha)
      for bi = 1, #bps do
        local bp = bps[bi]
        if bp and bp.type == "BILE_LOB" then
          local u = min(1, max(0, 1 - (bp.life or 0) / max(1, bp.maxLife or 40)))
          local tx, ty = bp.targetX or bp.x, bp.targetY or bp.y
          local ir = bp.impactRadius or 44
          local iry = ir * 0.72
          vg.setFillColor(0.08, 0.04, 0.02, 0.28 + 0.20 * u)
          vg.fillEllipse(tx, ty, ir * (0.38 + 0.62 * u), iry * (0.38 + 0.62 * u), 0, 18)
          vg.setStrokeColor("#140b07", 0.86)
          vg.setLineWidth(3.0)
          strokeCleanEllipse(tx, ty, ir, iry, 24)
          vg.setStrokeColor(u > 0.82 and "#c8ffcb" or "#44f05c", 0.82)
          vg.setLineWidth(1.6)
          strokeCleanEllipse(tx, ty, ir, iry, 24)
          local cRx = max(4, ir * (1.0 - u * 0.84))
          strokeCleanEllipse(tx, ty, cRx, cRx * 0.72, 20)
          -- Moving airborne glob shadow
          local shS = max(0.45, 1.0 - (bp.arcZ or 0) / 180)
          vg.setFillColor(0.08, 0.04, 0.02, 0.38 * shS)
          vg.fillEllipse(bp.x, bp.y + 4, 12 * shS, 7 * shS, 0, 12)
        elseif bp and bp.type == "SANDSTONE_SHARD" then
          local sr = bp.radius or 8.5
          vg.setFillColor(0.08, 0.04, 0.02, 0.34)
          vg.fillEllipse(bp.x, bp.y + 6, sr * 0.95, sr * 0.46, 0, 10)
        elseif bp and bp.type == "BILE_SHARD" then
          local br = bp.radius or 7.5
          vg.setFillColor(0.08, 0.04, 0.02, 0.30)
          vg.fillEllipse(bp.x, bp.y + 6, br * 1.05, br * 0.42, 0, 10)
        elseif bp and bp.type == "MONOLITH_ORB" then
          local mr = bp.radius or 15
          vg.setFillColor(0.06, 0.03, 0.08, 0.38)
          vg.fillEllipse(bp.x, bp.y + 12, mr * 1.05, mr * 0.48, 0, 12)
        end
      end
      vg.pop()
      vg.reset()
    end

    -- Ground shadows for Monolith projectiles (OBSIDIAN_SHARD / BASALT_LANCE), capped at 16
    local ebsSh = world.enemyBullets
    if ebsSh and #ebsSh > 0 then
      local shDrawn = 0
      vg.reset()
      vg.push()
      vg.setAlpha(projAlpha)
      vg.setFillColor(0.06, 0.03, 0.08, 0.32)
      for ei = 1, #ebsSh do
        if shDrawn >= 16 then break end
        local eb = ebsSh[ei]
        if eb and eb.x and eb.y then
          local bt = eb.bulletType or eb.kind
          if bt == "BASALT_LANCE" or bt == "OBSIDIAN_SHARD" or eb.fromPillarShard then
            local sr = eb.radius or 7
            vg.fillEllipse(eb.x, eb.y + 9, sr * 1.15, sr * 0.46, 0, 8)
            shDrawn = shDrawn + 1
          end
        end
      end
      vg.pop()
      vg.reset()
    end

    local vortices = world.voidVortices or {}
    for i = 1, #vortices do
      local v = vortices[i]
      local frac = min(1, max(0, (v.life or 1) / max(1, v.maxLife or 220))) * projAlpha
      local pullR = v.pullRadius or 210
      local coreR = v.coreRadius or 34
      lg.setColor(0.42, 0.18, 0.72, 0.12 * frac); lg.circle("fill", v.x, v.y, pullR)
      lg.setColor(0.68, 0.40, 1.0, 0.48 * frac); lg.setLineWidth(2)
      for ring = 1, 3 do
        local ang = t * (1.2 + ring * 0.3) + ring * 2.0
        lg.arc("line", "open", v.x, v.y, coreR + ring * 26, ang, ang + 2.4)
      end
      lg.setColor(0.08, 0.02, 0.14, 0.92 * frac); lg.circle("fill", v.x, v.y, coreR)
      lg.setColor(0.75, 0.50, 1.0, 0.95 * frac); lg.setLineWidth(2.5); lg.circle("line", v.x, v.y, coreR)
    end

    local waves = world.shockwaves or {}
    for i = 1, #waves do
      local w = waves[i]
      local frac = min(1, max(0, (w.life or 1) / max(1, w.maxLife or 36)))
      local cr, cg, cb = hexToRgb(w.color or "#ff6348")
      lg.setColor(cr, cg, cb, 0.85 * frac * projAlpha); lg.setLineWidth(5 * frac + 2)
      lg.circle("line", w.x, w.y, w.curRadius or w.startRadius or 20)
    end
  end

  lg.setColor(1, 1, 1, 1)
end

-- Boss 2 (Ignis Lithos) projectile & airborne meteor helpers (stored on M to keep drawProjectiles under LuaJIT's 60-upvalue limit)
function M.drawMonolithHomingOrb(bp, r, ang, fc, simpleEffects)
  local pulse = 0.90 + 0.10 * sin(fc * 0.20 + (bp.x or 0) * 0.04)
  if not simpleEffects then
    vg.push()
    vg.rotate(ang)
    useLinGrad(-r * 2.5, 0, r * 0.4, 0, APOPHIS_BILE_FX.monolithProj.orbTailStops)
    vg.beginPath()
    vg.moveTo(-r * 2.5, 0)
    vg.quadraticCurveTo(-r * 0.9, -r * 0.72, r * 0.35, -r * 0.28)
    vg.lineTo(r * 0.35, r * 0.28)
    vg.quadraticCurveTo(-r * 0.9, r * 0.72, -r * 2.5, 0)
    vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)
    vg.pop()

    useRadGrad(0, 0, 2, 0, 0, r * 1.95 * pulse, APOPHIS_BILE_FX.monolithProj.orbHaloStops)
    vg.fillCircle(0, 0, r * 1.95 * pulse, 16)
    vg.setFillGradient(nil)
  end

  -- Counter-rotating antique gold octagonal/diamond rings (1 ring in low)
  vg.push()
  vg.rotate(fc * 0.09 + (bp.x or 0) * 0.02)
  vg.scale(1.0, 0.74)
  local or1 = r * 1.38
  vg.beginPath()
  vg.moveTo(0, -or1); vg.lineTo(or1, 0); vg.lineTo(0, or1); vg.lineTo(-or1, 0); vg.closePath()
  vg.setStrokeColor("#0c0912", 0.92); vg.setLineWidth(3.4); vg.stroke()
  vg.setStrokeColor("#ecd18c", 0.96); vg.setLineWidth(1.55); vg.stroke()
  vg.pop()

  if not simpleEffects then
    vg.push()
    vg.rotate(-fc * 0.12 - (bp.y or 0) * 0.02)
    vg.scale(0.76, 1.0)
    local or2 = r * 1.28
    vg.beginPath()
    vg.moveTo(0, -or2); vg.lineTo(or2, 0); vg.lineTo(0, or2); vg.lineTo(-or2, 0); vg.closePath()
    vg.setStrokeColor("#0c0912", 0.88); vg.setLineWidth(3.0); vg.stroke()
    vg.setStrokeColor("#cfb067", 0.92); vg.setLineWidth(1.3); vg.stroke()
    vg.pop()
  end

  -- Cracked obsidian-plum faceted core
  local cr = r * 0.88
  vg.setFillColor("#15111c")
  vg.beginPath()
  vg.moveTo(0, -cr); vg.lineTo(cr * 0.82, -cr * 0.56); vg.lineTo(cr, cr * 0.18)
  vg.lineTo(cr * 0.58, cr * 0.84); vg.lineTo(-cr * 0.58, cr * 0.84)
  vg.lineTo(-cr, cr * 0.18); vg.lineTo(-cr * 0.82, -cr * 0.56); vg.closePath()
  vg.fill()
  vg.setFillColor("#3c324a")
  vg.beginPath()
  vg.moveTo(0, -cr); vg.lineTo(-cr * 0.82, -cr * 0.56); vg.lineTo(-cr, cr * 0.18); vg.lineTo(0, 0); vg.closePath()
  vg.fill()
  vg.setStrokeColor("#0c0912"); vg.setLineWidth(2.2)
  vg.beginPath()
  vg.moveTo(0, -cr); vg.lineTo(cr * 0.82, -cr * 0.56); vg.lineTo(cr, cr * 0.18)
  vg.lineTo(cr * 0.58, cr * 0.84); vg.lineTo(-cr * 0.58, cr * 0.84)
  vg.lineTo(-cr, cr * 0.18); vg.lineTo(-cr * 0.82, -cr * 0.56); vg.closePath()
  vg.stroke()

  -- Ignis Lithos echo: fiery vertical slit eye core
  local erx, ery = r * 0.28, r * 0.62
  vg.setFillColor("#ff8a24", 0.94)
  vg.beginPath()
  vg.moveTo(0, -ery); vg.lineTo(erx, 0); vg.lineTo(0, ery); vg.lineTo(-erx, 0); vg.closePath()
  vg.fill()
  vg.setFillColor("#ffd272")
  vg.beginPath()
  vg.moveTo(0, -ery * 0.72); vg.lineTo(erx * 0.62, 0); vg.lineTo(0, ery * 0.72); vg.lineTo(-erx * 0.62, 0); vg.closePath()
  vg.fill()
  vg.setFillColor("#fff6cc")
  vg.fillEllipse(0, 0, erx * 0.28, ery * 0.45, 0, 8)
end

function M.drawFallingRockMeteors(world, t, projAlpha, simpleEffects)
  local fTels = world.bossTelegraphs
  if not fTels or #fTels == 0 then return end
  for ti = 1, #fTels do
    local tel = fTels[ti]
    if tel and tel.type == "FALLING_ROCK" then
      local maxT = max(1, tel.maxTimer or 52)
      local p = min(1, max(0, 1 - (tel.timer or 0) / maxT))
      if p > 0.52 then
        local tx, ty = tel.x or 0, tel.y or 0
        local fallT = (p - 0.52) / 0.48
        local alt = (1 - fallT * fallT) * 130
        local ry = ty - alt
        local mSpin = fallT * 1.45 + (tel.seed or ti * 0.9) * 0.35

        vg.push()
        vg.setAlpha(projAlpha)
        vg.setLineJoin("bevel")

        useLinGrad(tx, ry - 4, tx, ry - 58, METEOR_SMOKE_STOPS)
        vg.beginPath()
        vg.moveTo(tx - 14, ry - 4)
        vg.quadraticCurveTo(tx - 9, ry - 30, tx, ry - 60)
        vg.quadraticCurveTo(tx + 9, ry - 30, tx + 14, ry - 4)
        vg.closePath()
        vg.fill()
        vg.setFillGradient(nil)

        if not simpleEffects then
          for si = -1, 1, 2 do
            local sx = tx + si * (15 + sin(fallT * 4 + si) * 3)
            local sy = ry - 20 - (si > 0 and 8 or 2)
            vg.setFillColor("#241d2e")
            vg.beginPath()
            vg.moveTo(sx, sy - 4.2); vg.lineTo(sx + 3.4, sy + 1.0); vg.lineTo(sx - 1.2, sy + 4.0); vg.lineTo(sx - 3.6, sy - 1.0)
            vg.closePath(); vg.fill()
            vg.setStrokeColor("#0c0912"); vg.setLineWidth(1.2); vg.stroke()
          end
          vg.setFillColor("#ff9436")
          vg.fillCircle(tx - 6 + sin(t * 2 + ti) * 3, ry - 28, 2.0, 6)
          vg.setFillColor("#fff4b8")
          vg.fillCircle(tx + 5 - sin(t * 2.4 + ti) * 3, ry - 22, 1.6, 6)
        end

        vg.push()
        vg.translate(tx, ry)
        vg.rotate(mSpin)
        vg.setFillColor("#15111c")
        vg.beginPath()
        vg.moveTo(0, -18); vg.lineTo(15, -4); vg.lineTo(11, 12); vg.lineTo(1, 17); vg.closePath()
        vg.fill()
        vg.setFillColor("#3c324a")
        vg.beginPath()
        vg.moveTo(0, -18); vg.lineTo(-15, -6); vg.lineTo(-11, 12); vg.lineTo(1, 17); vg.closePath()
        vg.fill()
        vg.setFillColor("#4d405e", 0.90)
        vg.beginPath()
        vg.moveTo(0, -18); vg.lineTo(-15, -6); vg.lineTo(-5, -2); vg.lineTo(7, -8); vg.closePath()
        vg.fill()
        vg.setStrokeColor("#cfb067", 0.88); vg.setLineWidth(1.4)
        vg.beginPath(); vg.moveTo(-12, -5); vg.lineTo(0, -13); vg.lineTo(12, -3); vg.stroke()
        vg.setStrokeColor("#ff8a24", 0.96); vg.setLineWidth(2.4)
        vg.beginPath()
        vg.moveTo(-9, -4); vg.lineTo(0, 1); vg.lineTo(9, -2)
        vg.moveTo(0, 1); vg.lineTo(2, 12)
        vg.stroke()
        vg.setStrokeColor("#fff3cc", 0.95); vg.setLineWidth(1.0)
        vg.stroke()
        vg.setFillColor("#fff6cc")
        vg.fillCircle(0, 1, 2.6, 8)
        vg.setStrokeColor("#0c0912"); vg.setLineWidth(2.6)
        vg.beginPath()
        vg.moveTo(0, -18); vg.lineTo(15, -4); vg.lineTo(11, 12); vg.lineTo(1, 17); vg.lineTo(-11, 12); vg.lineTo(-15, -6); vg.closePath()
        vg.stroke()
        vg.pop()

        vg.pop()
      end
    end
  end
end

function M.drawBasaltLance(ang)
  vg.rotate(ang)
  vg.setLineJoin("bevel")
  useLinGrad(-26, 0, 10, 0, BASALT_LANCE_TAIL)
  vg.beginPath(); vg.moveTo(-26, 0); vg.lineTo(-6, -4.6); vg.lineTo(10, 0); vg.lineTo(-6, 4.6); vg.closePath(); vg.fill()
  vg.setFillGradient(nil)
  vg.setFillColor("#15111c")
  vg.beginPath(); vg.moveTo(-13, 0); vg.lineTo(-8, -6.5); vg.lineTo(-3, -2.5); vg.lineTo(-5, 0); vg.closePath(); vg.fill()
  vg.setFillColor("#241d2e")
  vg.beginPath(); vg.moveTo(-13, 0); vg.lineTo(-5, 0); vg.lineTo(-3, 2.5); vg.lineTo(-8, 6.5); vg.closePath(); vg.fill()
  vg.setFillColor("#4d405e")
  vg.beginPath(); vg.moveTo(14, 0); vg.lineTo(-3, -5.2); vg.lineTo(-6, 0); vg.closePath(); vg.fill()
  vg.setFillColor("#15111c")
  vg.beginPath(); vg.moveTo(14, 0); vg.lineTo(-6, 0); vg.lineTo(-3, 5.2); vg.closePath(); vg.fill()
  vg.setFillColor("#cfb067")
  vg.beginPath(); vg.moveTo(-4.5, -5.8); vg.lineTo(-1.2, -5.8); vg.lineTo(-1.2, 5.8); vg.lineTo(-4.5, 5.8); vg.closePath(); vg.fill()
  vg.setStrokeColor("#ecd18c"); vg.setLineWidth(0.95)
  vg.beginPath(); vg.moveTo(-3.8, -5.2); vg.lineTo(-3.8, 0); vg.stroke()
  vg.setStrokeColor("#ff9436"); vg.setLineWidth(1.6)
  vg.beginPath(); vg.moveTo(-4, 0); vg.lineTo(11, 0); vg.stroke()
  vg.setFillColor("#fff6cc")
  vg.beginPath(); vg.moveTo(14, 0); vg.lineTo(7, -1.8); vg.lineTo(7, 1.8); vg.closePath(); vg.fill()
  vg.setStrokeColor("#0c0912"); vg.setLineWidth(1.85)
  vg.beginPath()
  vg.moveTo(14, 0); vg.lineTo(-3, -5.2); vg.lineTo(-8, -6.5); vg.lineTo(-13, 0)
  vg.lineTo(-8, 6.5); vg.lineTo(-3, 5.2); vg.closePath()
  vg.stroke()
end

function M.drawObsidianShard(sr, ang, fc, spinSpeed)
  vg.rotate(fc * (spinSpeed or 0.16) + ang)
  vg.setLineJoin("bevel")
  vg.setFillColor("#241d2e")
  vg.beginPath()
  vg.moveTo(sr * 1.38, 0); vg.lineTo(sr * 0.28, -sr * 0.82); vg.lineTo(-sr * 0.96, -sr * 0.44)
  vg.lineTo(-sr * 0.82, sr * 0.62); vg.lineTo(sr * 0.42, sr * 0.72); vg.closePath()
  vg.fill()
  vg.setFillColor("#5c3f4c", 0.92)
  vg.beginPath()
  vg.moveTo(sr * 1.34, 0); vg.lineTo(sr * 0.28, -sr * 0.78); vg.lineTo(-sr * 0.88, -sr * 0.40); vg.lineTo(0, sr * 0.04)
  vg.closePath(); vg.fill()
  vg.setFillColor("#15111c", 0.88)
  vg.beginPath()
  vg.moveTo(sr * 1.24, sr * 0.06); vg.lineTo(sr * 0.42, sr * 0.68); vg.lineTo(-sr * 0.76, sr * 0.56); vg.lineTo(-sr * 0.04, sr * 0.02)
  vg.closePath(); vg.fill()
  vg.setStrokeColor("#ff9436", 0.94); vg.setLineWidth(1.25)
  vg.beginPath(); vg.moveTo(-sr * 0.56, -sr * 0.10); vg.lineTo(sr * 0.12, sr * 0.08); vg.lineTo(sr * 0.72, -sr * 0.12); vg.stroke()
  vg.setStrokeColor("#ecd18c", 0.95); vg.setLineWidth(1.3)
  vg.beginPath(); vg.moveTo(sr * 1.36, 0); vg.lineTo(sr * 0.28, -sr * 0.78); vg.stroke()
  vg.setStrokeColor("#0c0912"); vg.setLineWidth(2.0)
  vg.beginPath()
  vg.moveTo(sr * 1.38, 0); vg.lineTo(sr * 0.28, -sr * 0.82); vg.lineTo(-sr * 0.96, -sr * 0.44)
  vg.lineTo(-sr * 0.82, sr * 0.62); vg.lineTo(sr * 0.42, sr * 0.72); vg.closePath()
  vg.stroke()
end

-- Air-layer projectiles (drawn AFTER entities)
function M.drawProjectiles(world, frameCount, playerRef, cam)
  if not world then return end
  local projAlpha = deathAnimation.getProjectileFadeAlpha(world)
  if projAlpha <= 0.001 then return end
  local lg = love.graphics
  local fc = frameCount or 0
  local t = fc * 0.12

  local ab = world.currentBoss
  if ab and ab.bossId == 5 and not ab.dead and ((ab.desertCataclysm and ab.desertCataclysm.active) or (ab.cataclysmBoltTimer or 0) > 0) then
    drawApophisCataclysmAirFX(ab, ab.desertCataclysm, fc, projAlpha)
  end

  -- Boss 1 VAMPIRE_TELEPORT: Organic translucent black mist + 32 directed small black bats flying origin -> destination
  local tels = world.bossTelegraphs or {}
  if #tels > 0 then
    local drewAny = false
    for i = 1, #tels do
      local tel = tels[i]
      if tel and tel.type == "VAMPIRE_TELEPORT" then
        if not drewAny then
          drewAny = true
          vg.push()
          vg.mulAlpha(projAlpha)
        end
        local maxT = max(1, tel.maxTimer or 50)
        local p = min(1, max(0, 1 - (tel.timer or 0) / maxT))
        local ox, oy = tel.originX or tel.x, tel.originY or tel.y
        local tx, ty = tel.x, tel.y
        local dx, dy = tx - ox, ty - oy
        local dist = math.sqrt(dx * dx + dy * dy)
        local baseAng = (dist > 0.5) and math.atan2(dy, dx) or 0
        local perpX, perpY = -sin(baseAng), cos(baseAng)
        local seed = tel.seed or 0

        -- 1. Origin dispersing translucent black mist (p < 0.32)
        if p < 0.32 then
          local oa = (1 - p / 0.32) * 0.52
          for m = 1, 3 do
            local mr = 38 + p * 68 + m * 14
            local mx = ox + cos(m * 2.1 + fc * 0.08) * (10 + p * 26)
            local my = oy + sin(m * 2.1 + fc * 0.08) * (6 + p * 18)
            vg.push()
            vg.mulAlpha(oa)
            vg.setFillGradient(vg.radialGradientCompiled(mx, my, 4, mx, my, mr, G_BLACK_MIST_SOFT))
            vg.fillCircle(mx, my, mr, 18)
            vg.setFillGradient(nil)
            vg.pop()
          end
        end

        -- 2. Travelling translucent black mist cloud following the moving bat flock center
        for m = 1, 7 do
          local frac = max(0, min(1, p - (m - 1) * 0.055))
          local easeF = frac * frac * (3 - 2 * frac)
          local mx = ox + dx * easeF + perpX * sin(fc * 0.14 + m * 1.6 + seed) * (18 + (m % 3) * 8)
          local my = oy + dy * easeF + perpY * sin(fc * 0.14 + m * 1.6 + seed) * (18 + (m % 3) * 8) - sin(frac * PI) * 14
          local mr = 28 + (m % 4) * 9 + sin(frac * PI) * 12
          local ma = sin(max(0.08, min(0.92, p)) * PI) * (0.48 - (m - 1) * 0.032)
          if ma > 0.02 then
            vg.push()
            vg.mulAlpha(ma)
            vg.setFillGradient(vg.radialGradientCompiled(mx, my, 2, mx, my, mr, G_BLACK_MIST_SOFT))
            vg.fillCircle(mx, my, mr, 16)
            vg.setFillGradient(nil)
            vg.pop()
          end
        end

        -- 3. Destination swirling translucent black mist (p > 0.58)
        if p > 0.58 then
          local dp = (p - 0.58) / 0.42
          for m = 1, 3 do
            local angM = fc * 0.18 + m * (TAU / 3)
            local mr = 32 + dp * 28 + m * 8
            local mx = tx + cos(angM) * (18 * (1 - dp))
            local my = ty + sin(angM) * (12 * (1 - dp))
            vg.push()
            vg.mulAlpha(dp * 0.58)
            vg.setFillGradient(vg.radialGradientCompiled(mx, my, 3, mx, my, mr, G_BLACK_MIST_SOFT))
            vg.fillCircle(mx, my, mr, 18)
            vg.setFillGradient(nil)
            vg.pop()
          end
        end

        -- 4. 32 small black bats physically flying from origin -> destination
        for b = 1, 32 do
          local sKey = seed + b * 31.7
          local delay = hashUnit(sKey) * 0.22
          local dur = 0.58 + hashUnit(sKey + 1.1) * 0.18
          local u = (p - delay) / dur
          if u > -0.05 and u < 1.08 then
            local uc = max(0, min(1, u))
            local ease = uc * uc * (3 - 2 * uc)
            local arcAmp = (hashUnit(sKey + 2.3) - 0.5) * 112
            local bobAmp = 6 + hashUnit(sKey + 3.7) * 16
            local bobFreq = 6.0 + hashUnit(sKey + 4.9) * 5.0
            local lat = sin(uc * PI) * arcAmp + sin(uc * bobFreq + b) * bobAmp
            local bx = ox + dx * ease + perpX * lat
            local by = oy + dy * ease + perpY * lat - sin(uc * PI) * (16 + (b % 5) * 5)

            local heading = baseAng
            if uc > 0.85 then
              -- Tight inward spiral coalescing into destination (tx, ty)
              local sp = (uc - 0.85) / 0.15
              local spAng = sp * TAU * 1.15 + b * 0.8
              local spR = (1 - sp) * 28
              bx = bx + (tx + cos(spAng) * spR - bx) * sp
              by = by + (ty + sin(spAng) * spR - by) * sp
              heading = spAng + PI * 0.5
            else
              local dLat = cos(uc * PI) * arcAmp * PI * 0.008
              heading = baseAng + dLat
            end

            local bScale = 0.72 + hashUnit(sKey + 6.1) * 0.46
            local flap = sin(fc * (0.62 + (b % 4) * 0.09) + b * 1.3) * 6.2
            local bAlpha = 1.0
            if u < 0.06 then bAlpha = max(0, (u + 0.05) / 0.11)
            elseif uc > 0.88 then bAlpha = max(0, 1 - (uc - 0.88) / 0.12) end
            drawSmallBlackBat(bx, by, bScale, flap, heading, bAlpha)
          end
        end

        -- 5. Reforming gothic Vampire Lord silhouette rising at destination (p > 0.72, strictly convex sub-parts)
        if p > 0.72 then
          local rp = min(1, (p - 0.72) / 0.28)
          local rScale = 0.42 + rp * 0.58
          vg.push()
          vg.translate(tx, ty)
          vg.scale(rScale, rScale)
          vg.mulAlpha(rp * 0.88)

          -- 1. Unfolding lateral bat wings (strictly convex quad + outer tip triangle per side)
          for side = -1, 1, 2 do
            vg.push()
            vg.scale(side, 1)
            local wOpen = 0.45 + 0.55 * rp
            vg.setFillColor("#0a0108")
            vg.beginPath()
            vg.moveTo(14, -14)
            vg.lineTo(48 * wOpen, -34 * wOpen)
            vg.lineTo(44 * wOpen, 10)
            vg.lineTo(18, 18)
            vg.closePath()
            vg.fill()
            vg.beginPath()
            vg.moveTo(48 * wOpen, -34 * wOpen)
            vg.lineTo(74 * wOpen, -12 * wOpen)
            vg.lineTo(44 * wOpen, 10)
            vg.closePath()
            vg.fill()
            vg.setStrokeColor(1, 23 / 255, 68 / 255, rp * 0.55)
            vg.setLineWidth(1.3)
            vg.beginPath()
            vg.moveTo(14, -14)
            vg.lineTo(48 * wOpen, -34 * wOpen)
            vg.lineTo(74 * wOpen, -12 * wOpen)
            vg.stroke()
            vg.pop()
          end

          -- 2. Tapered imperial cloak (convex pentagon)
          vg.setFillColor("#070109")
          vg.beginPath()
          vg.moveTo(-22, -16)
          vg.lineTo(22, -16)
          vg.lineTo(24, 46)
          vg.lineTo(0, 52)
          vg.lineTo(-24, 46)
          vg.closePath()
          vg.fill()

          -- 3. Swept Dracula high collar on shoulders (convex quad per side)
          for side = -1, 1, 2 do
            vg.push()
            vg.scale(side, 1)
            vg.setFillColor("#090106")
            vg.beginPath()
            vg.moveTo(10, -16)
            vg.lineTo(26, -40)
            vg.lineTo(20, -14)
            vg.lineTo(10, -8)
            vg.closePath()
            vg.fill()
            vg.setStrokeColor(212 / 255, 169 / 255, 40 / 255, rp * 0.45)
            vg.setLineWidth(0.95)
            vg.beginPath()
            vg.moveTo(10, -16); vg.lineTo(26, -40)
            vg.stroke()
            vg.pop()
          end

          -- 4. 3 imperial crown spikes emerging above the head (triangles)
          vg.setFillColor("#14040a")
          vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, rp * 0.55)
          vg.setLineWidth(0.85)
          for sIdx = -1, 1 do
            local sx = sIdx * 6
            local sh = (sIdx == 0) and 14 or 9
            vg.beginPath()
            vg.moveTo(sx - 2.6, -34)
            vg.lineTo(sx, -34 - sh * rp)
            vg.lineTo(sx + 2.6, -34)
            vg.closePath()
            vg.fill()
            vg.stroke()
          end

          -- 5. Awakening crimson eyes + thin ether trails + subtle heart ruby at (0, 2)
          local eA = min(1, rp * 1.35)
          vg.setStrokeColor(1, 23 / 255, 68 / 255, eA * 0.62)
          vg.setLineWidth(1.4)
          vg.beginPath()
          vg.moveTo(-6, -24); vg.quadraticCurveTo(-12, -28, -18, -25)
          vg.moveTo(6, -24); vg.quadraticCurveTo(12, -28, 18, -25)
          vg.stroke()
          vg.setFillColor(1, 23 / 255, 68 / 255, eA)
          vg.fillEllipse(-6, -24, 3.6, 1.9, 0.18, 10)
          vg.fillEllipse(6, -24, 3.6, 1.9, -0.18, 10)

          local hr = 2.6 + sin(fc * 0.4) * 0.6
          vg.setFillColor(1, 23 / 255, 68 / 255, rp * 0.90)
          vg.beginPath()
          vg.moveTo(0, 2 - hr * 1.25); vg.lineTo(hr, 2)
          vg.lineTo(0, 2 + hr * 1.25); vg.lineTo(-hr, 2)
          vg.closePath()
          vg.fill()

          vg.pop()
        end
      end
    end
    if drewAny then
      vg.pop()
    end
  end

  local bullets = world.bullets or {}
  if #bullets > 0 then
    vg.reset()
    vg.push()
    vg.setAlpha(projAlpha)
    for i = 1, #bullets do
      local b = bullets[i]
      if b.type == "HAMMER_SLAM" then
        -- Roland's Hammer Slam renders exclusively via black ground fissures in groundCracks.drawGroundCraters
      elseif b.type == "STAFF" then
        staffRenderer.drawStaffBullet(b, fc)
      elseif b.type == "SWORD" then
        local isSpectral = not not (b.isSpectral or (playerRef and (playerRef.invisTimer or 0) > 0))
        local isEvolved = not not b.isEvolved
        local trail = b.trail
        if trail and #trail > 0 then
          local tLen = #trail
          local numPts = min(MAX_SWORD_TRAIL_PTS, tLen + 1)
          swordTrailX[1] = b.x
          swordTrailY[1] = b.y
          for ti = 1, numPts - 1 do
            local pt = trail[ti]
            swordTrailX[ti + 1] = pt.x
            swordTrailY[ti + 1] = pt.y
          end

          if numPts >= 2 then
            if graphicsQuality.isPerformance() then
              vg.push()
              if isSpectral then
                vg.setStrokeColor(186 / 255, 230 / 255, 253 / 255, 0.72)
              elseif isEvolved then
                vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, 0.72)
              else
                vg.setStrokeColor(168 / 255, 85 / 255, 247 / 255, 0.68)
              end
              vg.setLineWidth(max(1.5, (b.radius or 5) * 0.55))
              vg.setLineCap("round")
              vg.setLineJoin("round")
              vg.beginPath()
              vg.moveTo(swordTrailX[1], swordTrailY[1])
              for ti = 2, numPts do
                vg.lineTo(swordTrailX[ti], swordTrailY[ti])
              end
              vg.stroke()
              vg.pop()
            else
              local baseW = max(2.8, (b.radius or 5) * 0.65)
              local denom = (numPts - 1 > 0) and (numPts - 1) or 1
              for ti = 0, numPts - 1 do
                local idx = ti + 1
                local ptx, pty = swordTrailX[idx], swordTrailY[idx]
                local progress = ti / denom
                local currentW = baseW * ((1 - progress) ^ 0.95)
                local segAng = b.angle or 0
                if ti < numPts - 1 then
                  segAng = atan2(swordTrailY[idx + 1] - pty, swordTrailX[idx + 1] - ptx)
                elseif ti > 0 then
                  segAng = atan2(pty - swordTrailY[idx - 1], ptx - swordTrailX[idx - 1])
                end
                local perpX = -sin(segAng)
                local perpY = cos(segAng)
                swordLeftX[idx] = ptx + perpX * currentW
                swordLeftY[idx] = pty + perpY * currentW
                swordRightX[idx] = ptx - perpX * currentW
                swordRightY[idx] = pty - perpY * currentW
              end

              vg.push()
              if isSpectral then
                drawProjRibbonMesh(numPts, 243 / 255, 232 / 255, 1.0, 0.92, 124 / 255, 58 / 255, 237 / 255, 0.0)
              elseif isEvolved then
                drawProjRibbonMesh(numPts, 254 / 255, 240 / 255, 138 / 255, 0.88, 217 / 255, 119 / 255, 6 / 255, 0.0)
              else
                drawProjRibbonMesh(numPts, 192 / 255, 132 / 255, 252 / 255, 0.85, 88 / 255, 28 / 255, 135 / 255, 0.0)
              end

              -- Razor white inner streak
              vg.setStrokeColor(1, 1, 1, 0.92)
              vg.setLineWidth(max(1.0, (b.radius or 5) * 0.24))
              vg.setLineCap("round")
              vg.beginPath()
              vg.moveTo(swordTrailX[1], swordTrailY[1])
              local spineCut = min(numPts, 4)
              for ti = 2, spineCut do
                vg.lineTo(swordTrailX[ti], swordTrailY[ti])
              end
              vg.stroke()
              vg.pop()
            end
          end
        end

        swordOptsScratch.isEvolved = isEvolved
        swordOptsScratch.isSpectral = isSpectral
        swordOptsScratch.isDetailed = not graphicsQuality.isPerformance()
        swordOptsScratch.inFlight = true
        local dScale = isEvolved and 1.08 or 0.85
        vg.push()
        vg.translate(b.x, b.y)
        vg.rotate(b.angle or 0)
        vg.scale(dScale, dScale)
        kaelHero.drawDagger(nil, swordOptsScratch)
        vg.pop()
      elseif b.type == "POTION" then
        local r = b.radius or 8
        local isEvo = not not b.isEvolved
        local trail = b.trail
        if trail and #trail > 0 then
          local tLen = #trail
          local numPts = min(MAX_SWORD_TRAIL_PTS, tLen + 1)
          swordTrailX[1] = b.x
          swordTrailY[1] = b.y
          for ti = 1, numPts - 1 do
            local pt = trail[ti]
            swordTrailX[ti + 1] = pt.x
            swordTrailY[ti + 1] = pt.y
          end

          if numPts >= 2 then
            if graphicsQuality.isPerformance() then
              vg.push()
              vg.setStrokeColor(isEvo and 162 / 255 or 155 / 255, isEvo and 155 / 255 or 89 / 255, isEvo and 254 / 255 or 182 / 255, 0.65)
              vg.setLineWidth(max(1.5, r * 0.55))
              vg.setLineCap("round")
              vg.setLineJoin("round")
              vg.beginPath()
              vg.moveTo(swordTrailX[1], swordTrailY[1])
              for ti = 2, numPts do
                vg.lineTo(swordTrailX[ti], swordTrailY[ti])
              end
              vg.stroke()
              vg.pop()
            else
              local baseW = max(3.0, r * 0.62)
              local denom = (numPts - 1 > 0) and (numPts - 1) or 1
              for ti = 0, numPts - 1 do
                local idx = ti + 1
                local ptx, pty = swordTrailX[idx], swordTrailY[idx]
                local progress = ti / denom
                local currentW = baseW * ((1 - progress) ^ 0.90)
                local segAng = b.angle or 0
                if ti < numPts - 1 then
                  segAng = atan2(swordTrailY[idx + 1] - pty, swordTrailX[idx + 1] - ptx)
                elseif ti > 0 then
                  segAng = atan2(pty - swordTrailY[idx - 1], ptx - swordTrailX[idx - 1])
                end
                local perpX = -sin(segAng)
                local perpY = cos(segAng)
                swordLeftX[idx] = ptx + perpX * currentW
                swordLeftY[idx] = pty + perpY * currentW
                swordRightX[idx] = ptx - perpX * currentW
                swordRightY[idx] = pty - perpY * currentW
              end

              vg.push()
              if isEvo then
                drawProjRibbonMesh(numPts, 224 / 255, 205 / 255, 1.0, 0.84, 108 / 255, 92 / 255, 231 / 255, 0.0)
              else
                drawProjRibbonMesh(numPts, 214 / 255, 162 / 255, 232 / 255, 0.78, 108 / 255, 52 / 255, 131 / 255, 0.0)
              end

              -- Two subtle trailing acid droplets
              vg.setFillColor(isEvo and 224 / 255 or 214 / 255, isEvo and 205 / 255 or 162 / 255, isEvo and 1.0 or 232 / 255, 0.72)
              if numPts >= 2 then
                vg.fillCircle(swordTrailX[2] + 1.5, swordTrailY[2] - 2.0, 1.35, 8)
              end
              if numPts >= 3 then
                vg.fillCircle(swordTrailX[3] - 1.2, swordTrailY[3] + 1.8, 1.0, 8)
              end
              vg.pop()
            end
          end
        end

        potionOptsScratch.tFrame = fc
        potionOptsScratch.isEvolved = isEvo
        potionOptsScratch.isVolatile = false
        potionOptsScratch.isDetailed = not graphicsQuality.isPerformance()
        potionOptsScratch.inFlight = true
        local fScale = r / 6.8
        vg.push()
        vg.translate(b.x, b.y)
        vg.rotate(b.angle or 0)
        vg.scale(fScale, fScale)
        valeriaHero.drawFlask(potionOptsScratch)
        vg.pop()
      end
    end
    vg.pop()
    vg.reset()
    lg.setShader()
    lg.setColor(1, 1, 1, 1)
  end

  local simpleEffects = graphicsQuality.isPerformance()

  -- Boss Boomerang / Homing Projectiles (SOUL_SCYTHE full 213L JS port, MONOLITH_ORB)
  local bps = world.bossProjectiles or {}
  if #bps > 0 then
    vg.reset()
    for i = 1, #bps do
      local bp = bps[i]
      if bp.type == "SOUL_SCYTHE" then
        drawSoulScythe(bp, t, projAlpha)
      elseif bp.type == "BILE_LOB" then
        local u = min(1, max(0, 1 - (bp.life or 0) / max(1, bp.maxLife or 40)))
        local drawX = bp.x or 0
        local drawY = (bp.y or 0) - (bp.arcZ or 0)
        local dx = (bp.targetX or drawX) - (bp.startX or drawX)
        local dy = ((bp.targetY or bp.y or 0) - (bp.startY or bp.y or 0)) + (bp.startZ or 0) - cos(u * PI) * (bp.arcHeight or 90) * PI
        local globAng = atan2(dy, dx)
        local gr = max(8, (bp.radius or 12))
        vg.push()
        vg.setAlpha(projAlpha)
        vg.translate(drawX, drawY)
        vg.rotate(globAng)
        if not simpleEffects then
          useRadGrad(0, 0, 2, 0, 0, gr * 1.45, APOPHIS_BILE_HALO_STOPS)
          vg.fillEllipse(0, 0, gr * 1.55, gr * 0.90, 0, 14)
          vg.setFillGradient(nil)
        end
        -- Tapered translucent emerald vapor/droplet tail behind elongated glob
        vg.setFillColor("#18a836", 0.44)
        vg.beginPath()
        vg.moveTo(-gr * 0.85, -gr * 0.34)
        vg.quadraticCurveTo(-gr * 2.15, -gr * 0.16, -gr * 3.10, 0)
        vg.quadraticCurveTo(-gr * 2.15, gr * 0.16, -gr * 0.85, gr * 0.34)
        vg.closePath()
        vg.fill()
        vg.setFillColor("#2cd646", 0.88)
        vg.fillCircle(-gr * 1.75, sin(fc * 0.25 + i) * 2.2, gr * 0.20, 6)
        vg.fillCircle(-gr * 2.45, -sin(fc * 0.20 + i) * 2.4, gr * 0.13, 6)
        -- Elongated viscous bile spit silhouette (1.55x length x 0.64x width)
        vg.setFillColor("#0b3d17")
        vg.setStrokeColor("#06180a")
        vg.setLineWidth(1.5)
        vg.beginPath()
        vg.moveTo(gr * 1.55, 0)
        vg.quadraticCurveTo(gr * 0.90, -gr * 0.64, -gr * 0.48, -gr * 0.46)
        vg.quadraticCurveTo(-gr * 1.48, 0, -gr * 0.48, gr * 0.46)
        vg.quadraticCurveTo(gr * 0.90, gr * 0.64, gr * 1.55, 0)
        vg.closePath()
        vg.fill()
        vg.stroke()
        -- Bright neon emerald core & crisp mint wet glint
        vg.setFillColor("#44f05c", 0.95)
        vg.fillEllipse(gr * 0.28, 0, gr * 0.72, gr * 0.28, 0, 10)
        vg.setFillColor("#c8ffcb")
        vg.fillEllipse(gr * 0.56, -gr * 0.12, gr * 0.36, gr * 0.10, -0.18, 8)
        vg.pop()
      elseif bp.type == "SANDSTONE_SHARD" then
        local vsr = (bp.radius or 8.5) * 1.08
        local sang = bp.angle or 0
        vg.push()
        vg.setAlpha(projAlpha)
        vg.translate(bp.x, bp.y)
        vg.rotate(sang)
        -- Faceted 5-vertex ochre-gold sandstone splinter with luminous ivory tip & crisp ink
        vg.setFillColor("#9a6a35")
        vg.beginPath()
        vg.moveTo(vsr * 1.44, 0)
        vg.lineTo(vsr * 0.34, -vsr * 0.78)
        vg.lineTo(-vsr * 0.96, -vsr * 0.46)
        vg.lineTo(-vsr * 1.12, vsr * 0.36)
        vg.lineTo(vsr * 0.18, vsr * 0.72)
        vg.closePath()
        vg.fill()
        -- Upper lit ochre-gold bevel
        vg.setFillColor("#ddb474", 0.95)
        vg.beginPath()
        vg.moveTo(vsr * 1.38, -vsr * 0.02)
        vg.lineTo(vsr * 0.34, -vsr * 0.74)
        vg.lineTo(-vsr * 0.88, -vsr * 0.42)
        vg.lineTo(vsr * 0.06, -vsr * 0.10)
        vg.closePath()
        vg.fill()
        -- Lower shaded umber facet
        vg.setFillColor("#4d2c15", 0.82)
        vg.beginPath()
        vg.moveTo(vsr * 1.24, vsr * 0.06)
        vg.lineTo(vsr * 0.18, vsr * 0.68)
        vg.lineTo(-vsr * 1.04, vsr * 0.34)
        vg.lineTo(-vsr * 0.08, vsr * 0.08)
        vg.closePath()
        vg.fill()
        -- Luminous ivory tip facet for instant contrast over ochre sand
        vg.setFillColor("#fff4c6", 0.96)
        vg.beginPath()
        vg.moveTo(vsr * 1.44, 0)
        vg.lineTo(vsr * 0.66, -vsr * 0.46)
        vg.lineTo(vsr * 0.56, vsr * 0.18)
        vg.closePath()
        vg.fill()
        -- Central fracture crease & front specular edge
        vg.setStrokeColor("#2d180c", 0.88)
        vg.setLineWidth(1.0)
        vg.beginPath()
        vg.moveTo(-vsr * 0.55, -vsr * 0.12)
        vg.lineTo(vsr * 0.12, vsr * 0.04)
        vg.lineTo(vsr * 0.62, -vsr * 0.16)
        vg.stroke()
        vg.setStrokeColor("#fff4c6", 0.90)
        vg.setLineWidth(1.45)
        vg.beginPath()
        vg.moveTo(vsr * 1.40, -vsr * 0.02)
        vg.lineTo(vsr * 0.34, -vsr * 0.74)
        vg.stroke()
        -- Reinforced outer ink drawn last
        vg.setLineJoin("bevel")
        vg.setStrokeColor("#140b07")
        vg.setLineWidth(2.1)
        vg.beginPath()
        vg.moveTo(vsr * 1.44, 0)
        vg.lineTo(vsr * 0.34, -vsr * 0.78)
        vg.lineTo(-vsr * 0.96, -vsr * 0.46)
        vg.lineTo(-vsr * 1.12, vsr * 0.36)
        vg.lineTo(vsr * 0.18, vsr * 0.72)
        vg.closePath()
        vg.stroke()
        vg.pop()
      elseif bp.type == "BILE_SHARD" then
        local vbr = (bp.radius or 7.5) * 1.08
        local bang = bp.angle or atan2(bp.vy or 0, bp.vx or 1)
        vg.push()
        vg.setAlpha(projAlpha)
        vg.translate(bp.x, bp.y)
        vg.rotate(bang)
        -- Short directional wake + 2 crisp streak lines + trailing droplet
        vg.setFillColor("#18a836", 0.40)
        vg.beginPath()
        vg.moveTo(-vbr * 0.55, -vbr * 0.28)
        vg.lineTo(-vbr * 2.35, 0)
        vg.lineTo(-vbr * 0.55, vbr * 0.28)
        vg.closePath()
        vg.fill()
        vg.setLineCap("round")
        vg.setStrokeColor("#44f05c", 0.86)
        vg.setLineWidth(1.65)
        vg.beginPath()
        vg.moveTo(-vbr * 0.45, -vbr * 0.34)
        vg.lineTo(-vbr * 2.55, -vbr * 0.14)
        vg.stroke()
        vg.setStrokeColor("#c8ffcb", 0.82)
        vg.setLineWidth(1.25)
        vg.beginPath()
        vg.moveTo(-vbr * 0.65, vbr * 0.30)
        vg.lineTo(-vbr * 2.15, vbr * 0.12)
        vg.stroke()
        vg.setFillColor("#2cd646", 0.88)
        vg.fillCircle(-vbr * 2.75, 0, vbr * 0.19, 6)
        -- Elongated venom dart/drop silhouette
        vg.setFillColor("#12852a")
        vg.beginPath()
        vg.moveTo(vbr * 1.55, 0)
        vg.quadraticCurveTo(vbr * 0.62, -vbr * 0.62, -vbr * 0.38, -vbr * 0.42)
        vg.quadraticCurveTo(-vbr * 1.12, 0, -vbr * 0.38, vbr * 0.42)
        vg.quadraticCurveTo(vbr * 0.62, vbr * 0.62, vbr * 1.55, 0)
        vg.closePath()
        vg.fill()
        -- Neon emerald core & enlarged crisp mint luminous tip
        vg.setFillColor("#44f05c", 0.96)
        vg.fillEllipse(vbr * 0.20, 0, vbr * 0.82, vbr * 0.34, 0, 10)
        vg.setFillColor("#c8ffcb", 0.98)
        vg.fillEllipse(vbr * 0.64, -vbr * 0.05, vbr * 0.50, vbr * 0.16, -0.14, 8)
        -- Reinforced outer ink drawn last
        vg.setLineJoin("round")
        vg.setStrokeColor("#06180a")
        vg.setLineWidth(2.0)
        vg.beginPath()
        vg.moveTo(vbr * 1.55, 0)
        vg.quadraticCurveTo(vbr * 0.62, -vbr * 0.62, -vbr * 0.38, -vbr * 0.42)
        vg.quadraticCurveTo(-vbr * 1.12, 0, -vbr * 0.38, vbr * 0.42)
        vg.quadraticCurveTo(vbr * 0.62, vbr * 0.62, vbr * 1.55, 0)
        vg.closePath()
        vg.stroke()
        vg.pop()
      elseif bp.type == "MONOLITH_ORB" then
        local r = max(10, bp.radius or 15)
        local ang = bp.angle or math.atan2(bp.vy or 0, bp.vx or 1)
        vg.push()
        vg.setAlpha(projAlpha)
        vg.translate(bp.x, bp.y)
        M.drawMonolithHomingOrb(bp, r, ang, fc, simpleEffects)
        vg.pop()
      else
        local r = bp.radius or 14
        local ang = bp.angle or math.atan2(bp.vy or 0, bp.vx or 1)
        vg.push()
        vg.setAlpha(projAlpha)
        vg.translate(bp.x, bp.y)
        drawMagmaOrbLocal(r, ang, fc, bp.x or 0, simpleEffects)
        vg.pop()
      end
    end
    vg.reset()
  end

  -- Layer 2: Airborne Boss 2 FALLING_ROCK meteors (rendered ABOVE boss & hero!)
  M.drawFallingRockMeteors(world, t, projAlpha, simpleEffects)

  -- All typed Enemy / Boss Bullets (Stage 1-3 refactored with zero-alloc eb.color palettes + camera frustum culling)
  local ebList = world.enemyBullets or {}
  if #ebList > 0 then
    local activeBoss = world.currentBoss
    local hasCam = (cam ~= nil and cam.x ~= nil and cam.y ~= nil)
    local vL, vR, vT, vB
    if hasCam then
      vL = cam.x - 100
      vR = cam.x + (cam.camViewW or cam.viewW or 1280) + 100
      vT = cam.y - 100
      vB = cam.y + (cam.camViewH or cam.viewH or 720) + 100
    end
    vg.reset()
    vg.push()
    vg.setAlpha(projAlpha)
    local sBatch = ensureSniperArrowBatch()
    sBatch:clear()
    for i = 1, #ebList do
      local eb = ebList[i]
      local bType = eb.bulletType or eb.kind or "DEFAULT"
      if bType == "THORN" then bType = "THORN_SPIKE"
      elseif bType == "ENEMY_BULLET" or bType == "MINIBOSS_BULLET" then bType = "DEFAULT" end
      if bType == "DEFAULT" then
        if eb.isBoulder then bType = "BOULDER"
        elseif ((eb.isBossProjectile and activeBoss and activeBoss.bossId == 3) or eb.isReaperProjectile) then
          bType = eb.isAstralBlade and "ASTRAL_SCYTHE_SHARD" or "REAPER_SOUL_ORB"
        end
      end

      local skipCull = false
      local chainPx, chainPy
      if hasCam then
        local ex, ey = eb.x, eb.y
        if ex < vL or ex > vR or ey < vT or ey > vB then
          if bType == "CHAIN_HOOK" then
            local pe = eb.parentEntity
            if pe and not pe.dead and (pe.hp or 1) > 0 then
              local pR = pe.radius or 16
              local pF = pe.facing or 1
              chainPx = pe.x + pF * pR * (eb.anchorLocalX or 0.68)
              chainPy = pe.y + pR * (eb.anchorLocalY or -0.02)
              eb.parentX, eb.parentY = chainPx, chainPy
            else
              chainPx, chainPy = eb.parentX, eb.parentY
            end
            if not chainPx or not chainPy or chainPx < vL or chainPx > vR or chainPy < vT or chainPy > vB then
              skipCull = true
            end
          else
            skipCull = true
          end
        end
      end

      if not skipCull then
      local ang = eb.angle or math.atan2(eb.vy or 0, eb.vx or 1)
      local bRad = eb.radius or 5

      if bType == "SNIPER_ARROW" then
        local fadeA = eb.fadeAlpha
        local effA = projAlpha
        local fScale = 1.0
        if fadeA ~= nil and fadeA < 0.999 then
          if fadeA < 0 then fadeA = 0 end
          effA = effA * fadeA
          fScale = 0.78 + 0.22 * fadeA
        end
        sBatch:setColor(effA, effA, effA, effA)
        sBatch:add(eb.x, eb.y, ang, fScale, fScale, 36, 12)
      else
      vg.push()
      vg.translate(eb.x, eb.y)
      local fadeA = eb.fadeAlpha
      if fadeA ~= nil and fadeA < 0.999 then
        if fadeA < 0 then fadeA = 0 end
        vg.mulAlpha(fadeA)
        if bType ~= "CHAIN_HOOK" then
          local fScale = 0.78 + 0.22 * fadeA
          vg.scale(fScale, fScale)
        end
      end

      if bType == "REAPER_SOUL_ORB" then
        local isRed = (eb.color == "#ff4757" or eb.color == "255, 71, 87")
          or (activeBoss and activeBoss.bossId == 3 and (activeBoss.isEnraged or activeBoss.isPhase3))
        local primaryColor = isRed and "#ff4757" or "#00cec9"
        local secondaryColor = isRed and "#ff6b81" or "#81ecec"
        local coreColor = isRed and "#1e040c" or "#04161c"
        local tailStops = isRed and REAPER_ORB_RED_TRAIL or REAPER_ORB_CYAN_TRAIL
        local haloStops = isRed and REAPER_ORB_RED_HALO or REAPER_ORB_CYAN_HALO
        local r = eb.radius or 7
        local tailLen = max(16, r * 2.8)
        local baseR = r + sin(fc * 0.3 + eb.x * 0.05) * 0.6

        vg.rotate(ang)
        if isRed then
          drawLocalTaperMesh(-tailLen, r, r * 0.75, 1.0, 71 / 255, 87 / 255, 0.0, 1.0, 107 / 255, 129 / 255, 0.78)
          drawProjGlow(1.0, 71 / 255, 87 / 255, 0.55, baseR * 1.8)
        else
          drawLocalTaperMesh(-tailLen, r, r * 0.75, 0.0, 206 / 255, 201 / 255, 0.0, 129 / 255, 236 / 255, 236 / 255, 0.78)
          drawProjGlow(0.0, 206 / 255, 201 / 255, 0.55, baseR * 1.8)
        end

        vg.push()
        vg.rotate(fc * 0.16 + eb.x * 0.02)
        vg.setStrokeColor(secondaryColor); vg.setLineWidth(1.6)
        vg.beginPath(); vg.arc(0, 0, baseR * 1.15, -PI * 0.5 - 0.7, -PI * 0.5 + 0.7, false, 10); vg.stroke()
        vg.beginPath(); vg.arc(0, 0, baseR * 1.15, PI * 0.5 - 0.7, PI * 0.5 + 0.7, false, 10); vg.stroke()
        vg.pop()

        vg.setFillColor(coreColor); vg.fillCircle(0, 0, baseR * 0.85, 16)
        vg.setStrokeColor(primaryColor); vg.setLineWidth(1.4); vg.strokeCircle(0, 0, baseR * 0.85, 16)
        vg.setFillColor("#ffffff"); vg.fillCircle(baseR * 0.2, 0, max(1.4, baseR * 0.28), 8)

      elseif bType == "ASTRAL_SCYTHE_SHARD" then
        local isRed = (eb.color == "#ff4757" or eb.color == "255, 71, 87")
          or (activeBoss and (activeBoss.isEnraged or activeBoss.isPhase3))
        local mainColor = isRed and "#ff4757" or "#00cec9"
        local lightColor = isRed and "#ff6b81" or "#81ecec"
        vg.rotate(ang)
        if isRed then
          drawLocalTaperMesh(-22, 8, 6.5, 1.0, 71 / 255, 87 / 255, 0.0, 1.0, 107 / 255, 129 / 255, 0.80)
        else
          drawLocalTaperMesh(-22, 8, 6.5, 0.0, 206 / 255, 201 / 255, 0.0, 129 / 255, 236 / 255, 236 / 255, 0.80)
        end

        vg.setFillColor(isRed and "#2b0610" or "#072027")
        vg.setStrokeColor(lightColor); vg.setLineWidth(1.8)
        vg.beginPath()
        vg.moveTo(10, 0); vg.quadraticCurveTo(-2, -10, -14, -6)
        vg.quadraticCurveTo(-4, 0, -14, 6); vg.quadraticCurveTo(-2, 10, 10, 0)
        vg.closePath(); vg.fill(); vg.stroke()

        vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.2)
        vg.beginPath(); vg.moveTo(10, 0); vg.quadraticCurveTo(-2, -9, -12, -5); vg.stroke()
        vg.setFillColor(mainColor); vg.fillCircle(0, 0, 2.8, 10)

      elseif bType == "TECH" then
        local pal = getColorPalette(eb.color, "#ff5944")
        local r = max(4.5, bRad)
        local pulse = 1.0 + sin(fc * 0.35 + eb.x * 0.08) * 0.14
        vg.rotate(ang)
        -- Tapered ionic plasma tail
        useLinGrad(-26, 0, 5, 0, pal.plasmaTail)
        vg.beginPath()
        vg.moveTo(-26, 0)
        vg.quadraticCurveTo(-10, -r * 0.68, 5, -r * 0.32)
        vg.lineTo(5, r * 0.32)
        vg.quadraticCurveTo(-10, r * 0.68, -26, 0)
        vg.closePath()
        vg.fill()
        vg.setFillGradient(nil)
        -- Soft outer halo (skipped in Low mode)
        if not simpleEffects then
          useRadGrad(2, 0, 1, 2, 0, r * 2.1, pal.halo)
          vg.fillCircle(2, 0, r * 2.1, 16)
          vg.setFillGradient(nil)
        end
        -- Pulsing stabilizer energy fins
        vg.setFillColor(pal.lr, pal.lg, pal.lb, 0.72)
        vg.beginPath()
        vg.moveTo(-5, -r * 0.42); vg.lineTo(-10, -r * 1.02 * pulse); vg.lineTo(-1, -r * 0.56); vg.closePath(); vg.fill()
        vg.beginPath()
        vg.moveTo(-5, r * 0.42); vg.lineTo(-10, r * 1.02 * pulse); vg.lineTo(-1, r * 0.56); vg.closePath(); vg.fill()
        -- Sculpted plasma capsule warhead
        vg.setFillColor(pal.r, pal.g, pal.b, 1.0)
        vg.setStrokeColor("#0c101a")
        vg.setLineWidth(1.4)
        vg.beginPath()
        vg.moveTo(r * 1.65, 0)
        vg.quadraticCurveTo(r * 0.85, -r * 0.76, -r * 0.95, -r * 0.48)
        vg.lineTo(-r * 1.35, 0)
        vg.lineTo(-r * 0.95, r * 0.48)
        vg.quadraticCurveTo(r * 0.85, r * 0.76, r * 1.65, 0)
        vg.closePath()
        vg.fill(); vg.stroke()
        -- Front compression shock arc
        vg.setStrokeColor(pal.lr, pal.lg, pal.lb, 0.95)
        vg.setLineWidth(1.25)
        vg.beginPath()
        vg.arc(r * 0.35, 0, r * 0.78, -0.95, 0.95, false, 10)
        vg.stroke()
        -- Hot incandescent elliptical core
        vg.setFillColor("#ffffff")
        vg.fillEllipse(r * 0.30, 0, r * 0.72, r * 0.30, 0, 10)

      elseif bType == "FIRE_SHRAPNEL" then
        -- Smoke & ember tail aligned to velocity vector (never spins with shard!)
        vg.push()
        vg.rotate(ang)
        useLinGrad(-20, 0, 2, 0, FIRE_SMOKE_TAIL_STOPS)
        vg.beginPath()
        vg.moveTo(-20, 0)
        vg.quadraticCurveTo(-9, -5.2, 2, -2.5)
        vg.lineTo(2, 2.5)
        vg.quadraticCurveTo(-9, 5.2, -20, 0)
        vg.closePath()
        vg.fill()
        vg.setFillGradient(nil)
        if not simpleEffects then
          local eWave = sin(fc * 0.28 + eb.x * 0.1) * 1.8
          vg.setFillColor(243 / 255, 156 / 255, 18 / 255, 0.78)
          vg.fillCircle(-11, eWave, 1.3, 6)
          vg.setFillColor(255 / 255, 224 / 255, 130 / 255, 0.65)
          vg.fillCircle(-16, -eWave * 0.8, 0.95, 6)
        end
        vg.pop()
        -- Tumbling angular volcanic/metallic shrapnel core
        vg.push()
        vg.rotate(fc * 0.22 + eb.x * 0.13)
        vg.setFillColor("#8c2d12")
        vg.setStrokeColor("#1a1210")
        vg.setLineWidth(1.6)
        vg.beginPath()
        vg.moveTo(6.2, -0.8); vg.lineTo(2.4, -5.2); vg.lineTo(-4.6, -3.6)
        vg.lineTo(-6.0, 1.4); vg.lineTo(-1.2, 5.4); vg.lineTo(4.2, 3.6)
        vg.closePath()
        vg.fill(); vg.stroke()
        vg.setStrokeColor("#f39c12")
        vg.setLineWidth(1.1)
        vg.beginPath()
        vg.moveTo(-1.2, 5.4); vg.lineTo(4.2, 3.6); vg.lineTo(6.2, -0.8); vg.lineTo(2.4, -5.2)
        vg.stroke()
        vg.setFillColor("#fff4b8")
        vg.fillCircle(0.6, -0.3, 2.2, 10)
        vg.pop()

      elseif bType == "BASALT_LANCE" then
        M.drawBasaltLance(ang)

      elseif bType == "OBSIDIAN_SHARD" or eb.fromPillarShard then
        M.drawObsidianShard(max(6.0, bRad * 1.15), ang, fc, eb.spinSpeed)

      elseif bType == "CHAOS" then
        local cPulse = 1.0 + sin(fc * 0.25 + eb.x * 0.05) * 0.14
        local r = max(5.5, bRad)
        -- Short flaming chaos tail aligned to travel direction (zero shader)
        vg.push()
        vg.rotate(ang)
        drawLocalTaperMesh(-r * 2.8, r * 0.4, r * 0.72, 197 / 255, 108 / 255, 240 / 255, 0.0, 1.0, 71 / 255, 87 / 255, 0.80)
        vg.pop()
        if not simpleEffects then
          drawProjGlow(1.0, 71 / 255, 87 / 255, 0.55, r * 2.05 * cPulse)
        end
        -- Counter-rotating chaotic energy arcs
        vg.push()
        vg.rotate(fc * 0.16 + eb.x * 0.03)
        vg.setStrokeColor("#c56cf0"); vg.setLineWidth(1.45)
        vg.beginPath(); vg.arc(0, 0, r * 1.24, -0.75, 0.75, false, 10); vg.stroke()
        vg.beginPath(); vg.arc(0, 0, r * 1.24, PI - 0.75, PI + 0.75, false, 10); vg.stroke()
        vg.pop()
        vg.push()
        vg.rotate(-fc * 0.19 - eb.x * 0.02)
        vg.setStrokeColor("#ff6b81"); vg.setLineWidth(1.2)
        vg.beginPath(); vg.arc(0, 0, r * 1.02, 0.9, 2.0, false, 8); vg.stroke()
        vg.beginPath(); vg.arc(0, 0, r * 1.02, -2.24, -1.14, false, 8); vg.stroke()
        vg.pop()
        -- Fractured dark void core with crimson outline & asymmetric chaos cracks
        vg.setFillColor("#0d0512"); vg.fillCircle(0, 0, r * 0.86, 14)
        vg.setStrokeColor("#ff4757"); vg.setLineWidth(1.8); vg.strokeCircle(0, 0, r * 0.86, 14)
        vg.setStrokeColor("#ff7675"); vg.setLineWidth(1.05)
        vg.beginPath()
        vg.moveTo(0, 0); vg.lineTo(-r * 0.16, -r * 0.34); vg.lineTo(r * 0.08, -r * 0.66)
        vg.moveTo(0, 0); vg.lineTo(-r * 0.34, r * 0.08); vg.lineTo(-r * 0.60, r * 0.38)
        vg.moveTo(0, 0); vg.lineTo(r * 0.32, r * 0.14); vg.lineTo(r * 0.56, r * 0.44)
        vg.stroke()
        vg.setFillColor("#fff0f3"); vg.fillCircle(0, 0, max(1.2, r * 0.22), 8)
        -- 2 orbiting diamond sparks (replaces 3x3 square)
        local fAng = fc * 0.14 + eb.x * 0.04
        for spIdx = 0, 1 do
          local sa = fAng + spIdx * PI
          local sx = cos(sa) * (r * 1.38)
          local sy = sin(sa) * (r * 1.38)
          vg.setFillColor(spIdx == 0 and "#ff7675" or "#e056fd")
          vg.beginPath()
          vg.moveTo(sx, sy - 2.6); vg.lineTo(sx + 2.0, sy); vg.lineTo(sx, sy + 2.6); vg.lineTo(sx - 2.0, sy)
          vg.closePath(); vg.fill()
        end

      elseif bType == "ABYSSAL_BOLT" then
        drawAbyssalBoltLocal(ang, eb.radius or 5.5)

      elseif bType == "COSMIC_BOLT" then
        local sc = max(0.85, (eb.radius or 6) / 6.0)
        vg.rotate(ang)
        vg.scale(sc, sc)
        vg.setLineJoin("bevel")
        if not simpleEffects then
          useRadGrad(3, 0, 1, 3, 0, 13.5, COSMIC_HALO_STOPS)
          vg.fillCircle(3, 0, 13.5, 16)
          vg.setFillGradient(nil)
        end
        -- Double-feathered astral comet tail (magenta -> cyan -> white)
        useLinGrad(-22, 0, 9, 0, COSMIC_TAIL_STOPS)
        vg.beginPath()
        vg.moveTo(-22, 0)
        vg.quadraticCurveTo(-8, -5.6, 5, -2.4)
        vg.lineTo(9.5, 0)
        vg.lineTo(5, 2.4)
        vg.quadraticCurveTo(-8, 5.6, -22, 0)
        vg.closePath()
        vg.fill()
        vg.setFillGradient(nil)
        -- Secondary outer wing feathers
        vg.setFillColor("rgba(232, 67, 147, 0.42)")
        vg.beginPath()
        vg.moveTo(-15, 0); vg.lineTo(-4, -5.2); vg.lineTo(2, -1.8); vg.lineTo(-15, 0)
        vg.moveTo(-15, 0); vg.lineTo(-4, 5.2); vg.lineTo(2, 1.8); vg.lineTo(-15, 0)
        vg.closePath(); vg.fill()
        -- Sculpted void prism / 4-point star warhead
        vg.setFillColor("#14041d"); vg.setStrokeColor("#e84393"); vg.setLineWidth(1.1)
        vg.beginPath()
        vg.moveTo(11.0, 0); vg.lineTo(2.4, -3.2); vg.lineTo(-1.0, -5.8); vg.lineTo(-3.2, -1.8)
        vg.lineTo(-5.8, 0); vg.lineTo(-3.2, 1.8); vg.lineTo(-1.0, 5.8); vg.lineTo(2.4, 3.2)
        vg.closePath(); vg.fill(); vg.stroke()
        -- Tapered cyan energy needle spine
        vg.setFillColor("#81ecec")
        vg.beginPath()
        vg.moveTo(-11.0, 0); vg.lineTo(2.2, -1.35); vg.lineTo(10.2, 0); vg.lineTo(2.2, 1.35)
        vg.closePath(); vg.fill()
        -- Incandescent 4-point star core
        vg.setFillColor("#ffffff")
        vg.beginPath()
        vg.moveTo(7.8, 0); vg.lineTo(3.8, -1.15); vg.lineTo(2.8, -3.8); vg.lineTo(1.8, -1.15)
        vg.lineTo(-1.0, 0); vg.lineTo(1.8, 1.15); vg.lineTo(2.8, 3.8); vg.lineTo(3.8, 1.15)
        vg.closePath(); vg.fill()
        if not simpleEffects then
          local moteBob = sin(fc * 0.28 + (eb.x or 0) * 0.09) * 1.4
          vg.setFillColor("#81ecec"); vg.fillCircle(-12.5, -2.6 + moteBob * 0.6, 1.25, 6)
          vg.setFillColor("#fd79a8"); vg.fillCircle(-16.5, 2.2 - moteBob * 0.5, 1.05, 6)
        end

      elseif bType == "VAMPIRE_BAT" then
        vg.rotate(ang)
        drawLocalTaperMesh(-18, 2, 4, 1.0, 23 / 255, 68 / 255, 0.0, 1.0, 23 / 255, 68 / 255, 0.65)
        local flap = sin(fc * 0.5 + eb.x * 0.1) * 6
        vg.setFillColor("#120206"); vg.setStrokeColor("#ff1744"); vg.setLineWidth(1.4)
        vg.beginPath()
        vg.moveTo(7, 0); vg.lineTo(-2, -9 + flap); vg.lineTo(-5, -2); vg.lineTo(-8, 0)
        vg.lineTo(-5, 2); vg.lineTo(-2, 9 - flap); vg.closePath(); vg.fill(); vg.stroke()
        vg.setFillColor("#ffffff")
        vg.fillRect(3, -2, 1.5, 1.5); vg.fillRect(3, 1, 1.5, 1.5)

      elseif bType == "BLOOD_ORB" then
        local orbR = bRad + sin(fc * 0.28 + eb.x * 0.05) * 1.8
        drawProjGlow(1.0, 23 / 255, 68 / 255, 0.58, orbR * 1.8)
        vg.setFillColor("#200207"); vg.fillCircle(0, 0, orbR, 14)
        vg.setStrokeColor("#ff1744"); vg.setLineWidth(2.0); vg.strokeCircle(0, 0, orbR, 14)
        vg.setStrokeColor("rgba(255, 107, 129, 0.8)"); vg.setLineWidth(1.2)
        vg.strokeEllipse(0, 0, orbR * 1.35, orbR * 0.55, fc * 0.15, 18)
        vg.setFillColor("#ffffff"); vg.fillCircle(-orbR * 0.35, -orbR * 0.35, 2.2, 8)

      elseif bType == "BLOOD_CLAW" or bType == "BLOOD" then
        vg.rotate(ang)
        drawLocalTaperMesh(-16, 8, 6.0, 1.0, 23 / 255, 68 / 255, 0.0, 1.0, 23 / 255, 68 / 255, 0.78)
        vg.setFillColor("#ff1744"); vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.4)
        vg.beginPath(); vg.moveTo(10, 0); vg.lineTo(-4, -6); vg.quadraticCurveTo(0, 0, -4, 6); vg.closePath(); vg.fill(); vg.stroke()

      elseif bType == "BLOOD_DAGGER" then
        vg.rotate(ang)
        local spin = cos(fc * 0.22)
        vg.setFillColor("#ff1744"); vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.2)
        vg.beginPath(); vg.moveTo(12, 0); vg.lineTo(-2, -5 * spin); vg.lineTo(-10, 0); vg.lineTo(-2, 5 * spin); vg.closePath(); vg.fill(); vg.stroke()
        vg.setFillColor("#f1c40f")
        vg.fillRect(-3, -3.5, 2, 7); vg.fillRect(-11, -1.5, 3, 3)

      elseif bType == "SHADOW_ORB" then
        local pal = getColorPalette(eb.color, "#9b59b6")
        local r = max(5.2, eb.radius or 6.5)
        local baseR = r + sin(fc * 0.22 + eb.x * 0.05) * 0.55
        local tailLen = max(15, r * 2.6)
        vg.rotate(ang)
        -- 2 convex tapered diamonds (zero gradient shader switch)
        vg.setFillColor(pal.r, pal.g, pal.b, 0.34)
        vg.beginPath()
        vg.moveTo(-tailLen, 0); vg.lineTo(-2, -r * 0.72); vg.lineTo(r * 0.9, 0); vg.lineTo(-2, r * 0.72)
        vg.closePath(); vg.fill()
        vg.setFillColor(pal.lr, pal.lg, pal.lb, 0.52)
        vg.beginPath()
        vg.moveTo(-tailLen * 0.62, 0); vg.lineTo(-1, -r * 0.42); vg.lineTo(r * 0.65, 0); vg.lineTo(-1, r * 0.42)
        vg.closePath(); vg.fill()
        if not simpleEffects then
          vg.setFillColor(pal.r, pal.g, pal.b, 0.16)
          vg.fillCircle(0, 0, baseR * 1.9, 12)
          vg.setFillColor(pal.lr, pal.lg, pal.lb, 0.26)
          vg.fillCircle(0, 0, baseR * 1.32, 12)
        end
        vg.push()
        vg.rotate(fc * 0.15 + eb.x * 0.03)
        vg.setStrokeColor(pal.lr, pal.lg, pal.lb, 0.92); vg.setLineWidth(1.45)
        vg.beginPath(); vg.arc(0, 0, baseR * 1.18, -PI * 0.5 - 0.65, -PI * 0.5 + 0.65, false, 10); vg.stroke()
        vg.beginPath(); vg.arc(0, 0, baseR * 1.18, PI * 0.5 - 0.65, PI * 0.5 + 0.65, false, 10); vg.stroke()
        vg.pop()
        vg.setFillColor(pal.dr, pal.dg, pal.db, 1.0); vg.fillCircle(0, 0, baseR * 0.86, 12)
        vg.setStrokeColor(pal.r, pal.g, pal.b, 1.0); vg.setLineWidth(1.5); vg.strokeCircle(0, 0, baseR * 0.86, 12)
        vg.setFillColor("#ffffff"); vg.fillCircle(baseR * 0.18, 0, max(1.3, baseR * 0.28), 8)

      elseif bType == "BELL_WAVE" then
        local pal = getColorPalette(eb.color, "#ffd54f")
        local r = max(6.0, eb.radius or 6.0)
        local wavePulse = 1.0 + sin(fc * 0.30 + eb.x * 0.06) * 0.10
        vg.rotate(ang)
        -- 2 layered convex trail cones (eliminates concave quadratic triangulation + gradient shader switch)
        vg.setFillColor(1.0, 198 / 255, 48 / 255, 0.24)
        vg.beginPath()
        vg.moveTo(-18, 0); vg.lineTo(1.8, -r * 0.98); vg.lineTo(3.4, 0); vg.lineTo(1.8, r * 0.98)
        vg.closePath(); vg.fill()
        vg.setFillColor(1.0, 242 / 255, 180 / 255, 0.34)
        vg.beginPath()
        vg.moveTo(-11.5, 0); vg.lineTo(0.8, -r * 0.64); vg.lineTo(2.4, 0); vg.lineTo(0.8, r * 0.64)
        vg.closePath(); vg.fill()
        -- Outer dark bronze acoustic crescent
        vg.setStrokeColor("#1f1406"); vg.setLineWidth(4.2)
        vg.beginPath(); vg.arc(-2, 0, r * 1.12 * wavePulse, -1.08, 1.08, false, 10); vg.stroke()
        -- Primary golden toll wave
        vg.setStrokeColor(pal.r, pal.g, pal.b, 1.0); vg.setLineWidth(2.4)
        vg.beginPath(); vg.arc(-2, 0, r * 1.12 * wavePulse, -1.08, 1.08, false, 10); vg.stroke()
        -- Trailing echo crescent
        vg.setStrokeColor(pal.lr, pal.lg, pal.lb, 0.72); vg.setLineWidth(1.5)
        vg.beginPath(); vg.arc(-7.5, 0, r * 0.86 * wavePulse, -0.92, 0.92, false, 8); vg.stroke()
        -- Inner resonant highlight & chime tip sparks
        vg.setStrokeColor("#fff6cc"); vg.setLineWidth(1.1)
        vg.beginPath(); vg.arc(-1.8, 0, r * 1.14 * wavePulse, -0.78, 0.78, false, 8); vg.stroke()
        if not simpleEffects then
          local topX, topY = -2 + cos(-1.08) * r * 1.12 * wavePulse, sin(-1.08) * r * 1.12 * wavePulse
          vg.setFillColor("#fff6cc")
          vg.fillCircle(topX, topY, 1.2, 6)
          vg.fillCircle(topX, -topY, 1.2, 6)
        end

      elseif bType == "MIRROR_SHARD" then
        local pal = getColorPalette(eb.color, "#8be7ff")
        vg.rotate(ang)
        -- 2 convex translucent diamonds (zero gradient shader switch)
        vg.setFillColor(139 / 255, 231 / 255, 1.0, 0.34)
        vg.beginPath()
        vg.moveTo(-20, 0); vg.lineTo(-4, -3.6); vg.lineTo(8, 0); vg.lineTo(-4, 3.6)
        vg.closePath(); vg.fill()
        vg.setFillColor(237 / 255, 250 / 255, 1.0, 0.56)
        vg.beginPath()
        vg.moveTo(-12.5, 0); vg.lineTo(-2, -2.1); vg.lineTo(6.5, 0); vg.lineTo(-2, 2.1)
        vg.closePath(); vg.fill()
        -- Two-facet asymmetric glass shard with gothic ink outline
        vg.setFillColor("#edfaff"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.3)
        vg.beginPath(); vg.moveTo(10.5, 0); vg.lineTo(-1.5, -5.0); vg.lineTo(-8.5, -0.8); vg.lineTo(-3.5, 0.6); vg.closePath(); vg.fill(); vg.stroke()
        vg.setFillColor(pal.r * 0.72, pal.g * 0.84, pal.b * 0.96, 1.0); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.3)
        vg.beginPath(); vg.moveTo(10.5, 0); vg.lineTo(-3.5, 0.6); vg.lineTo(-8.5, -0.8); vg.lineTo(-4.0, 4.4); vg.closePath(); vg.fill(); vg.stroke()
        -- Fracture highlight line & 2 crossed convex diamonds (zero triangulation!)
        vg.setStrokeColor("#ffffff"); vg.setLineWidth(0.95)
        vg.beginPath(); vg.moveTo(-5.5, -0.2); vg.lineTo(8.5, 0); vg.stroke()
        vg.setFillColor("#ffffff")
        vg.beginPath()
        vg.moveTo(9.0, -3.2); vg.lineTo(9.8, 0); vg.lineTo(9.0, 3.2); vg.lineTo(8.2, 0)
        vg.closePath(); vg.fill()
        vg.beginPath()
        vg.moveTo(5.8, 0); vg.lineTo(9.0, -0.8); vg.lineTo(12.2, 0); vg.lineTo(9.0, 0.8)
        vg.closePath(); vg.fill()

      elseif bType == "RUNE_BOLT" then
        local pal = getColorPalette(eb.color, "#70a1ff")
        local r = max(5.5, eb.radius or 5.5)
        vg.push()
        vg.rotate(ang)
        -- 2 convex translucent diamonds (zero gradient shader switch)
        vg.setFillColor(pal.r, pal.g, pal.b, 0.34)
        vg.beginPath()
        vg.moveTo(-20, 0); vg.lineTo(-2, -r * 0.70); vg.lineTo(6, 0); vg.lineTo(-2, r * 0.70)
        vg.closePath(); vg.fill()
        vg.setFillColor(pal.lr, pal.lg, pal.lb, 0.52)
        vg.beginPath()
        vg.moveTo(-12.5, 0); vg.lineTo(-1, -r * 0.42); vg.lineTo(4.5, 0); vg.lineTo(-1, r * 0.42)
        vg.closePath(); vg.fill()
        vg.pop()
        if not simpleEffects then
          vg.setFillColor(pal.r, pal.g, pal.b, 0.16)
          vg.fillCircle(0, 0, r * 1.95, 12)
          vg.setFillColor(pal.lr, pal.lg, pal.lb, 0.28)
          vg.fillCircle(0, 0, r * 1.35, 12)
        end
        -- Rotating runic diamond seal
        vg.push()
        vg.rotate(fc * 0.12 + eb.x * 0.04)
        vg.setFillColor(pal.dr, pal.dg, pal.db, 1.0)
        vg.setStrokeColor("#0c101a"); vg.setLineWidth(2.6)
        vg.beginPath()
        vg.moveTo(0, -r * 1.15); vg.lineTo(r * 1.15, 0); vg.lineTo(0, r * 1.15); vg.lineTo(-r * 1.15, 0)
        vg.closePath(); vg.fill(); vg.stroke()
        vg.setStrokeColor(pal.r, pal.g, pal.b, 1.0); vg.setLineWidth(1.4)
        vg.stroke()
        -- Inner cross glyph
        vg.setStrokeColor("#e8f4ff"); vg.setLineWidth(1.0)
        vg.beginPath()
        vg.moveTo(0, -r * 0.68); vg.lineTo(0, r * 0.68)
        vg.moveTo(-r * 0.68, 0); vg.lineTo(r * 0.68, 0)
        vg.stroke()
        vg.pop()
        vg.setFillColor("#ffffff"); vg.fillCircle(0, 0, max(1.4, r * 0.30), 8)

      elseif bType == "ACID_SPIT" then
        local acidCol = (eb.color == "#ff4757" or eb.color == nil) and "#2ecc71" or eb.color
        local pal = getColorPalette(acidCol, "#2ecc71")
        local r = max(4.8, bRad)
        vg.rotate(ang)
        useLinGrad(-18, 0, 5, 0, pal.tail)
        vg.beginPath()
        vg.moveTo(-18, 0); vg.quadraticCurveTo(-6, -r * 0.65, 4, -r * 0.35)
        vg.lineTo(4, r * 0.35); vg.quadraticCurveTo(-6, r * 0.65, -18, 0)
        vg.closePath(); vg.fill()
        vg.setFillGradient(nil)
        -- 2 trailing acid droplets
        local dropW = sin(fc * 0.26 + eb.x * 0.08) * 1.6
        vg.setFillColor(pal.r, pal.g, pal.b, 0.85)
        vg.fillCircle(-8.5, dropW, 1.5, 8)
        vg.fillCircle(-13.5, -dropW * 0.7, 1.05, 8)
        -- Organic viscous acid droplet body with gothic ink outline
        vg.setFillColor(pal.r, pal.g, pal.b, 1.0)
        vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.4)
        vg.beginPath()
        vg.moveTo(r * 1.55, 0)
        vg.quadraticCurveTo(r * 1.15, -r * 0.88, -r * 0.55, -r * 0.58)
        vg.quadraticCurveTo(-r * 1.35, -r * 0.22, -r * 1.45, 0)
        vg.quadraticCurveTo(-r * 1.35, r * 0.22, -r * 0.55, r * 0.58)
        vg.quadraticCurveTo(r * 1.15, r * 0.88, r * 1.55, 0)
        vg.closePath(); vg.fill(); vg.stroke()
        -- Bright lime-toxic core & wet specular curve tucked inside droplet
        vg.setFillColor("#a3ff6e")
        vg.fillEllipse(r * 0.26, 0, r * 0.64, r * 0.34, 0, 10)
        vg.setStrokeColor("#f0fff4"); vg.setLineWidth(0.95)
        vg.beginPath()
        vg.arc(r * 0.14, r * 0.04, r * 0.42, -PI * 0.78, -PI * 0.24, false, 8)
        vg.stroke()

      elseif bType == "SNIPER_ARROW" then
        vg.rotate(ang)
        drawLocalTaperMesh(-26, 8, 2.5, 162 / 255, 155 / 255, 254 / 255, 0.0, 224 / 255, 86 / 255, 253 / 255, 0.78)
        vg.setStrokeColor("#dfe4ea"); vg.setLineWidth(2.0)
        vg.beginPath(); vg.moveTo(-16, 0); vg.lineTo(8, 0); vg.stroke()
        vg.setFillColor("#a29bfe")
        vg.beginPath(); vg.moveTo(-16, 0); vg.lineTo(-22, -4); vg.lineTo(-18, 0); vg.lineTo(-22, 4); vg.closePath(); vg.fill()
        vg.setFillColor("#e056fd"); vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.2)
        vg.beginPath(); vg.moveTo(8, -4); vg.lineTo(16, 0); vg.lineTo(8, 4); vg.lineTo(6, 0); vg.closePath(); vg.fill(); vg.stroke()
        vg.setFillColor("#ffffff"); vg.fillRect(8, -1, 3, 2)

      elseif bType == "CHAIN_HOOK" then
        -- Unified with love-app/tools/skins/enemies/chainFlayer.mjs:
        -- Chain emerges directly from the executioner's outstretched shackled hand (0.68, -0.02) in THROW pose!
        local px, py = chainPx, chainPy
        if not px or not py then
          local pe = eb.parentEntity
          if pe and not pe.dead and (pe.hp or 1) > 0 then
            local pR = pe.radius or 16
            local pF = pe.facing or 1
            px = pe.x + pF * pR * (eb.anchorLocalX or 0.68)
            py = pe.y + pR * (eb.anchorLocalY or -0.02)
            eb.parentX, eb.parentY = px, py
          else
            px, py = eb.parentX, eb.parentY
          end
        end
        if px and py then
          local rx, ry = px - eb.x, py - eb.y
          local chainLen = math.sqrt(rx * rx + ry * ry)
          if chainLen > 3 then
            local chainAng = math.atan2(-ry, -rx)
            -- Dark ink core spine so chain reads cleanly at any speed
            vg.setStrokeColor("#0c101a"); vg.setLineWidth(3.0)
            vg.beginPath(); vg.moveTo(rx, ry); vg.lineTo(0, 0); vg.stroke()
            -- Optimized alternating oval iron links (1 strokeEllipse pass per link, capped at 22)
            local step = 12.5
            local totalLinks = min(22, max(1, floor(chainLen / step)))
            for l = 0, totalLinks do
              local frac = l / totalLinks
              local lx = rx * (1 - frac)
              local ly = ry * (1 - frac)
              local broad = (l % 2 == 0)
              if broad then
                vg.setStrokeColor("#4a5868"); vg.setLineWidth(1.9)
                vg.strokeEllipse(lx, ly, 4.4, 2.2, chainAng, 8)
              else
                vg.setStrokeColor("#2f3b49"); vg.setLineWidth(1.5)
                vg.strokeEllipse(lx, ly, 4.0, 1.15, chainAng, 8)
              end
            end
          end
        end
        -- Barbed cold-steel prison hook (2 convex polygons -> zero triangulation!)
        vg.rotate(ang)
        -- Rear shackle collar
        vg.setFillColor("#35404e"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.3)
        vg.fillRect(-2.4, -2.3, 4.4, 4.6)
        vg.strokeRect(-2.4, -2.3, 4.4, 4.6)
        vg.setFillColor("#a6b7c9"); vg.fillCircle(-0.2, 0, 0.75, 6)
        -- Convex shank + bend
        vg.setFillColor("#b2c4d4"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.3)
        vg.beginPath()
        vg.moveTo(1.8, -2.0); vg.lineTo(7.4, -2.1); vg.lineTo(11.4, 0.6); vg.lineTo(11.6, 3.6)
        vg.lineTo(8.2, 2.8); vg.lineTo(7.2, 0.8); vg.lineTo(1.8, 1.1)
        vg.closePath(); vg.fill(); vg.stroke()
        -- Convex lower hook curve
        vg.setFillColor("#9ab0c4"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.3)
        vg.beginPath()
        vg.moveTo(11.6, 3.6); vg.lineTo(9.4, 7.2); vg.lineTo(4.4, 8.6); vg.lineTo(2.0, 5.6); vg.lineTo(7.8, 3.2)
        vg.closePath(); vg.fill(); vg.stroke()
        -- Top steel bevel highlight
        vg.setStrokeColor("#edf4fa"); vg.setLineWidth(0.85)
        vg.beginPath(); vg.moveTo(2.4, -1.2); vg.lineTo(7.0, -1.35); vg.quadraticCurveTo(9.9, -0.7, 10.4, 0.9); vg.stroke()
        -- Dried blood stain & sharp inner barb spike
        vg.setFillColor("#8f242e"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.0)
        vg.beginPath(); vg.moveTo(5.2, 5.2); vg.lineTo(4.2, 8.6); vg.lineTo(0.4, 6.4); vg.closePath(); vg.fill(); vg.stroke()

      elseif bType == "WEB_COCOON" then
        local r = eb.radius or 7
        vg.rotate(fc * 0.22 + eb.x)
        vg.setStrokeColor("rgba(223, 228, 234, 0.65)"); vg.setLineWidth(1.5)
        vg.beginPath(); vg.arc(0, 0, r + 3, 0, PI * 1.5, false, 14); vg.stroke()
        vg.setFillColor("#b2bec3"); vg.fillEllipse(0, 0, r, r * 0.75, 0, 14)
        vg.setStrokeColor("#636e72"); vg.setLineWidth(1.6); vg.strokeEllipse(0, 0, r, r * 0.75, 0, 14)
        vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.2)
        vg.beginPath(); vg.moveTo(-5, -4); vg.lineTo(5, 4); vg.moveTo(-5, 4); vg.lineTo(5, -4); vg.stroke()
        vg.setFillColor("#16a085"); vg.fillRect(-2, -2, 4, 4)

      elseif bType == "THORN_SPIKE" then
        -- Unified 1:1 with the 8 forged radial needles of maidenThorns.mjs
        vg.rotate(ang)
        -- Tapered dark amethyst slipstream
        vg.setFillColor("rgba(126, 31, 184, 0.42)")
        vg.beginPath(); vg.moveTo(-12, 0); vg.lineTo(-3, -2.4); vg.lineTo(-1, 0); vg.lineTo(-3, 2.4); vg.closePath(); vg.fill()
        -- Rear iron collar socket
        vg.setFillColor("#2b2d3b"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.2)
        vg.fillRect(-6.8, -2.2, 3.0, 4.4); vg.strokeRect(-6.8, -2.2, 3.0, 4.4)
        -- Two-facet forged steel needle with single outer ink contour
        vg.setFillColor("#d2d9e8")
        vg.beginPath(); vg.moveTo(-3.8, -2.5); vg.lineTo(10.5, 0); vg.lineTo(-3.8, 0); vg.closePath(); vg.fill()
        vg.setFillColor("#545b73")
        vg.beginPath(); vg.moveTo(-3.8, 0); vg.lineTo(10.5, 0); vg.lineTo(-3.8, 2.5); vg.closePath(); vg.fill()
        vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.3)
        vg.beginPath(); vg.moveTo(-3.8, -2.5); vg.lineTo(10.5, 0); vg.lineTo(-3.8, 2.5); vg.closePath(); vg.stroke()
        -- Contained amethyst fuller & hot tip
        vg.setFillColor("#e056fd")
        vg.beginPath(); vg.moveTo(-2.6, -0.75); vg.lineTo(8.0, 0); vg.lineTo(-2.6, 0.75); vg.closePath(); vg.fill()
        vg.setStrokeColor("#fff0ff"); vg.setLineWidth(0.95)
        vg.beginPath(); vg.moveTo(4.0, 0); vg.lineTo(9.6, 0); vg.stroke()

      elseif bType == "CHITIN_SPIKE" then
        vg.rotate(ang)
        -- Tapered venom-amethyst slipstream
        useLinGrad(-16, 0, 2, 0, CHITIN_TAIL_STOPS)
        vg.beginPath()
        vg.moveTo(-16, 0); vg.lineTo(-3, -3.0); vg.lineTo(2, 0); vg.lineTo(-3, 3.0)
        vg.closePath(); vg.fill()
        vg.setFillGradient(nil)
        -- Rear serrated chitin barbs
        vg.setFillColor("#1a2832"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.2)
        vg.beginPath()
        vg.moveTo(-2.5, -2.0); vg.lineTo(-7.8, -5.2); vg.lineTo(-5.8, -0.8); vg.lineTo(-8.5, 0)
        vg.lineTo(-5.8, 0.8); vg.lineTo(-7.8, 5.2); vg.lineTo(-2.5, 2.0)
        vg.closePath(); vg.fill(); vg.stroke()
        -- Two-facet organic chitin stinger with gothic ink outline
        vg.setFillColor("#7899ab"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.3)
        vg.beginPath(); vg.moveTo(-4.2, -3.1); vg.quadraticCurveTo(2.0, -2.4, 11.2, 0); vg.lineTo(-4.2, 0); vg.closePath(); vg.fill(); vg.stroke()
        vg.setFillColor("#223442"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.3)
        vg.beginPath(); vg.moveTo(-4.2, 0); vg.lineTo(11.2, 0); vg.quadraticCurveTo(2.0, 2.4, -4.2, 3.1); vg.closePath(); vg.fill(); vg.stroke()
        -- Glowing toxic teal-amethyst venom vein & razor tip
        vg.setFillColor("#00cec9")
        vg.beginPath(); vg.moveTo(-3.0, -0.95); vg.lineTo(7.4, 0); vg.lineTo(-3.0, 0.95); vg.closePath(); vg.fill()
        vg.setFillColor("#e056fd")
        vg.beginPath(); vg.moveTo(-1.0, -0.55); vg.lineTo(5.6, 0); vg.lineTo(-1.0, 0.55); vg.closePath(); vg.fill()
        vg.setStrokeColor("#e8ffff"); vg.setLineWidth(1.0)
        vg.beginPath(); vg.moveTo(4.2, 0); vg.lineTo(10.2, 0); vg.stroke()

      elseif bType == "SWARM_HORNET" or bType == "BAT" then
        vg.rotate(ang)
        local flap = sin(fc * 0.75 + eb.x) * 6
        vg.setFillColor("rgba(178, 190, 195, 0.6)")
        vg.fillEllipse(-2, -6 + flap * 0.3, 4, math.abs(flap) + 2, -0.4, 12)
        vg.fillEllipse(-2, 6 - flap * 0.3, 4, math.abs(flap) + 2, 0.4, 12)
        vg.setFillColor("#16a085"); vg.fillEllipse(0, 0, 6, 3, 0, 12)
        vg.setStrokeColor("#0e6251"); vg.setLineWidth(1.2); vg.strokeEllipse(0, 0, 6, 3, 0, 12)
        vg.setFillColor("#f1c40f")
        vg.beginPath(); vg.moveTo(5, -1.5); vg.lineTo(10, 0); vg.lineTo(5, 1.5); vg.closePath(); vg.fill()
        vg.setFillColor("#ff4757")
        vg.fillRect(2, -2, 1.5, 1.5); vg.fillRect(2, 0.5, 1.5, 1.5)

      elseif bType == "BOULDER" then
        local br = eb.radius or 12
        local arcProg = eb.maxLife and max(0, min(1, 1 - (eb.life or 0) / max(1, eb.maxLife))) or 0.5
        local arcH = sin(arcProg * PI) * 36
        local shadowScale = max(0.4, 1 - arcH / 60)
        vg.setFillColor("rgba(0, 0, 0, 0.35)")
        vg.fillEllipse(0, arcH, br * shadowScale * 1.25, br * shadowScale * 0.65, 0, 16)
        vg.translate(0, -arcH)
        vg.rotate(fc * 0.14 + eb.x * 0.05)
        vg.setFillColor("#2d3436"); vg.setStrokeColor("#1e272e"); vg.setLineWidth(2.4)
        vg.beginPath()
        vg.moveTo(-br, -br * 0.4); vg.lineTo(-br * 0.4, -br); vg.lineTo(br * 0.6, -br * 0.8)
        vg.lineTo(br, -br * 0.2); vg.lineTo(br * 0.8, br * 0.7); vg.lineTo(-br * 0.2, br); vg.lineTo(-br * 0.9, br * 0.5)
        vg.closePath(); vg.fill(); vg.stroke()
        vg.setStrokeColor("#d35400"); vg.setLineWidth(2.2)
        vg.beginPath()
        vg.moveTo(-br * 0.6, -br * 0.2); vg.lineTo(0, 0); vg.lineTo(br * 0.5, br * 0.3)
        vg.moveTo(0, 0); vg.lineTo(br * 0.2, -br * 0.6); vg.stroke()
        vg.setStrokeColor("#f1c40f"); vg.setLineWidth(1.2)
        vg.beginPath(); vg.moveTo(-br * 0.3, -br * 0.1); vg.lineTo(0, 0); vg.lineTo(br * 0.3, br * 0.15); vg.stroke()
        vg.setFillColor("#f39c12"); vg.fillCircle(0, 0, br * 0.25, 10)

      elseif bType == "MAGMA_ORB" then
        drawMagmaOrbLocal(max(5.5, bRad), ang, fc, eb.x or 0, simpleEffects)

      elseif bType == "PHALANX_JAVELIN" then
        local pal = getColorPalette(eb.color, "#74b9ff")
        vg.rotate(ang)
        vg.setLineJoin("bevel")
        -- Metallic slipstream tail
        useLinGrad(-18, 0, 4, 0, pal.tail)
        vg.beginPath()
        vg.moveTo(-18, 0); vg.lineTo(-4, -2.6); vg.lineTo(4, 0); vg.lineTo(-4, 2.6)
        vg.closePath(); vg.fill()
        vg.setFillGradient(nil)
        -- Rear dark steel stabilizer fins
        vg.setFillColor("#1f2a38"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.1)
        vg.beginPath()
        vg.moveTo(-4.0, -1.6); vg.lineTo(-9.5, -4.6); vg.lineTo(-7.2, -1.0)
        vg.lineTo(-9.8, 0); vg.lineTo(-7.2, 1.0); vg.lineTo(-9.5, 4.6); vg.lineTo(-4.0, 1.6)
        vg.closePath(); vg.fill(); vg.stroke()
        -- Steel collar with energized band
        vg.setFillColor("#1f2a38"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.1)
        vg.fillRect(-4.6, -2.3, 3.8, 4.6)
        vg.strokeRect(-4.6, -2.3, 3.8, 4.6)
        vg.setFillColor(pal.r, pal.g, pal.b, 1.0)
        vg.fillRect(-3.5, -1.6, 1.6, 3.2)
        -- Forged two-facet broadhead spear tip
        vg.setFillColor("#d9ecff"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.1)
        vg.beginPath(); vg.moveTo(-0.8, -3.5); vg.lineTo(12.2, 0); vg.lineTo(-0.8, 0); vg.closePath(); vg.fill(); vg.stroke()
        vg.setFillColor("#4a627d"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.1)
        vg.beginPath(); vg.moveTo(-0.8, 0); vg.lineTo(12.2, 0); vg.lineTo(-0.8, 3.5); vg.closePath(); vg.fill(); vg.stroke()
        -- Energized central fuller & tapered razor edge glint
        vg.setFillColor(pal.r, pal.g, pal.b, 0.95)
        vg.beginPath(); vg.moveTo(0.2, -0.95); vg.lineTo(8.8, 0); vg.lineTo(0.2, 0.95); vg.closePath(); vg.fill()
        vg.setFillColor("#ffffff")
        vg.beginPath(); vg.moveTo(2.2, -0.52); vg.lineTo(11.6, 0); vg.lineTo(2.2, 0.52); vg.lineTo(3.6, 0); vg.closePath(); vg.fill()

      elseif bType == "QUANTUM_SHARD" then
        local pal = getColorPalette(eb.color, "#81ecec")
        vg.rotate(ang)
        vg.setLineJoin("bevel")
        -- Electric cyan-violet refraction wake
        useLinGrad(-22, 0, 8, 0, QUANTUM_TAIL_STOPS)
        vg.beginPath()
        vg.moveTo(-22, 0); vg.lineTo(-4, -3.8); vg.lineTo(8, 0); vg.lineTo(-4, 3.8)
        vg.closePath(); vg.fill()
        vg.setFillGradient(nil)
        -- Sleek filled trailing phase ghost chevron (skipped in Low mode)
        if not simpleEffects then
          vg.setFillColor("rgba(162, 155, 254, 0.75)")
          vg.beginPath()
          vg.moveTo(-12.2, -4.4); vg.lineTo(-5.0, 0); vg.lineTo(-12.2, 4.4)
          vg.lineTo(-13.2, 3.3); vg.lineTo(-7.8, 0); vg.lineTo(-13.2, -3.3)
          vg.closePath(); vg.fill()
        end
        -- Twin-facet elongated quantum blade prism
        vg.setFillColor("#c7f9ff"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.1)
        vg.beginPath()
        vg.moveTo(12.4, 0); vg.lineTo(1.2, -4.8); vg.lineTo(-6.8, -1.6); vg.lineTo(-2.8, 0)
        vg.closePath(); vg.fill(); vg.stroke()
        vg.setFillColor("#127487"); vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.1)
        vg.beginPath()
        vg.moveTo(12.4, 0); vg.lineTo(-2.8, 0); vg.lineTo(-6.8, 1.6); vg.lineTo(1.2, 4.8)
        vg.closePath(); vg.fill(); vg.stroke()
        -- Internal dimensional rift & tapered white leading edge
        vg.setFillColor(pal.lr, pal.lg, pal.lb, 0.92)
        vg.beginPath(); vg.moveTo(-3.6, 0); vg.lineTo(2.4, -1.1); vg.lineTo(9.8, 0); vg.lineTo(2.4, 1.1); vg.closePath(); vg.fill()
        vg.setFillColor("#ffffff")
        vg.beginPath(); vg.moveTo(1.4, -0.55); vg.lineTo(11.8, 0); vg.lineTo(1.4, 0.55); vg.lineTo(3.2, 0); vg.closePath(); vg.fill()

      else
        -- DEFAULT dynamic-palette orb fallback
        local pal = getColorPalette(eb.color, "#ff7675")
        local r = max(4.5, bRad)
        vg.push()
        vg.rotate(ang)
        useLinGrad(-r * 2.2, 0, r * 0.4, 0, pal.tail)
        vg.beginPath()
        vg.moveTo(-r * 2.2, 0); vg.lineTo(-r * 0.2, -r * 0.68); vg.lineTo(r * 0.4, 0); vg.lineTo(-r * 0.2, r * 0.68)
        vg.closePath(); vg.fill()
        vg.setFillGradient(nil)
        vg.pop()
        if not simpleEffects then
          useRadGrad(0, 0, 1, 0, 0, r * 1.75, pal.halo)
          vg.fillCircle(0, 0, r * 1.75, 16)
          vg.setFillGradient(nil)
        end
        vg.setFillColor(pal.r, pal.g, pal.b, 1.0); vg.fillCircle(0, 0, r, 16)
        vg.setStrokeColor("#0c101a"); vg.setLineWidth(1.6); strokeCleanCircle(0, 0, r, 18)
        vg.setStrokeColor(pal.lr, pal.lg, pal.lb, 0.85); vg.setLineWidth(1.05)
        strokeCleanCircle(0, 0, r * 0.72, 16)
        vg.setFillColor("#ffffff")
        vg.fillCircle(-r * 0.30, -r * 0.30, max(1.1, r * 0.28), 8)
      end

      vg.pop()
      end
      end
    end
    vg.pop()
    vg.reset()
    if sBatch:getCount() > 0 then
      local prevSh = lg.getShader()
      local prevB, prevA = lg.getBlendMode()
      if prevSh then lg.setShader() end
      lg.setBlendMode("alpha", "premultiplied")
      lg.setColor(1, 1, 1, 1)
      lg.draw(sBatch)
      lg.setBlendMode(prevB, prevA)
      if prevSh then lg.setShader(prevSh) end
    end
  end

  lg.setColor(1, 1, 1, 1)
end

return M
