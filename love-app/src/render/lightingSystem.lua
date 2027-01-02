-- High-Quality Dynamic 2D Lighting & Biome Atmosphere System (Desktop 0.5x / Android 0.35x)
-- Renders prioritized real world light sources into a half-res additive lightCanvas via 1 GPU SpriteBatch,
-- then composites ONCE with biome ambient tint & sky gradient via zero-copy sceneCanvas <-> litCanvas swap.

local environment = require("src.render.environment")
local deathAnimation = require("src.render.deathAnimation")
local arenaObstacles = require("src.world.arenaObstacles")
local apophisIntro = require("src.render.bosses.apophisIntro")
local vampireLordIntro = require("src.render.bosses.vampireLordIntro")
local supremeReaperIntro = require("src.render.bosses.supremeReaperIntro")
local ignisUlt = require("src.render.ignisUlt")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor
local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt
local TAU = math.pi * 2
local PI = math.pi

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

local function smoothstep(t)
  if t <= 0 then return 0 end
  if t >= 1 then return 1 end
  return t * t * (3 - 2 * t)
end

local function lerp(a, b, t)
  return a + (b - a) * t
end

local function seg(p, a, b)
  if b <= a then return (p >= b) and 1 or 0 end
  return clamp01((p - a) / (b - a))
end

local BIOME_PROFILES = {
  CEMETERY  = { ambient = { 0.58, 0.65, 0.78 }, skyTint = { 0.80, 0.90, 1.00 }, skyDir = { -0.66, -0.75 }, skyGrad = 0.11, litBoost = 1.32, contrast = 1.06, saturation = 1.05 },
  VAMPIRE   = { ambient = { 0.50, 0.47, 0.64 }, skyTint = { 0.95, 0.68, 0.82 }, skyDir = { -0.72, -0.69 }, skyGrad = 0.13, litBoost = 1.38, contrast = 1.07, saturation = 1.07 },
  DESERT    = { ambient = { 0.77, 0.66, 0.55 }, skyTint = { 1.00, 0.86, 0.62 }, skyDir = { -0.78, -0.62 }, skyGrad = 0.12, litBoost = 1.24, contrast = 1.05, saturation = 1.06 },
  SANDWORM  = { ambient = { 0.72, 0.58, 0.46 }, skyTint = { 1.00, 0.78, 0.50 }, skyDir = { -0.82, -0.57 }, skyGrad = 0.14, litBoost = 1.28, contrast = 1.06, saturation = 1.07 },
  ASHLANDS  = { ambient = { 0.62, 0.56, 0.56 }, skyTint = { 0.98, 0.78, 0.66 }, skyDir = { -0.68, -0.73 }, skyGrad = 0.12, litBoost = 1.32, contrast = 1.07, saturation = 1.06 },
  MONOLITH  = { ambient = { 0.72, 0.76, 0.84 }, skyTint = { 0.84, 0.90, 1.00 }, skyDir = { -0.60, -0.80 }, skyGrad = 0.10, litBoost = 1.24, contrast = 1.05, saturation = 1.06 },
  HIGHLANDS = { ambient = { 0.66, 0.71, 0.78 }, skyTint = { 0.88, 0.95, 1.00 }, skyDir = { -0.62, -0.78 }, skyGrad = 0.10, litBoost = 1.26, contrast = 1.05, saturation = 1.04 },
  REAPER    = { ambient = { 0.49, 0.61, 0.67 }, skyTint = { 0.68, 0.96, 1.00 }, skyDir = { -0.70, -0.71 }, skyGrad = 0.12, litBoost = 1.36, contrast = 1.06, saturation = 1.06 },
  SANCTUARY = { ambient = { 0.58, 0.56, 0.73 }, skyTint = { 0.90, 0.84, 1.00 }, skyDir = { -0.66, -0.75 }, skyGrad = 0.11, litBoost = 1.32, contrast = 1.06, saturation = 1.06 },
  ABYSS     = { ambient = { 0.48, 0.45, 0.63 }, skyTint = { 0.66, 0.88, 1.00 }, skyDir = { -0.50, -0.86 }, skyGrad = 0.10, litBoost = 1.42, contrast = 1.08, saturation = 1.09 },
}

local SANDWORM_P2_PROFILE = {
  ambient    = { 0.48, 0.42, 0.36 },
  skyTint    = { 0.76, 0.88, 0.62 },
  skyGrad    = 0.16,
  litBoost   = 1.36,
  contrast   = 1.11,
  saturation = 1.09,
}

local REAPER_P2_PROFILE = {
  ambient    = { 0.38, 0.42, 0.48 },
  skyTint    = { 0.86, 0.56, 0.62 },
  skyGrad    = 0.16,
  litBoost   = 1.44,
  contrast   = 1.11,
  saturation = 1.09,
}

local REAPER_P3_PROFILE = {
  ambient    = { 0.34, 0.33, 0.39 },
  skyTint    = { 0.96, 0.78, 0.54 },
  skyGrad    = 0.18,
  litBoost   = 1.48,
  contrast   = 1.13,
  saturation = 1.11,
}

local BOSS5_SPINE_LIGHT_NODES = {
  { idx = 1,  rad = 250, r = 0.26, g = 0.96, b = 0.42, int = 0.50, isHead = true },
  { idx = 6,  rad = 190, r = 0.24, g = 0.96, b = 0.42, int = 0.36, isHead = false },
  { idx = 12, rad = 155, r = 0.22, g = 0.92, b = 0.40, int = 0.26, isHead = false },
}

local HERO_LIGHTS = {
  KNIGHT    = { 1.00, 0.86, 0.56, 232, 0.62 },
  MAGE      = { 1.00, 0.64, 0.26, 244, 0.66 },
  ALCHEMIST = { 0.62, 0.92, 0.68, 224, 0.60 },
  ROGUE     = { 0.76, 0.70, 1.00, 215, 0.58 },
  BARBARIAN = { 1.00, 0.62, 0.34, 228, 0.62 },
}

local BEAM_LIGHT_FRACS = { 0.20, 0.46, 0.72, 0.96 }
local SCORCH_LIGHT_FRACS = { 0.18, 0.50, 0.82 }

local BOSS_LIGHTS = {
  [1] = { 0.96, 0.24, 0.36, 290, 0.72 },
  [2] = { 1.00, 0.80, 0.56, 255, 0.44 },
  [3] = { 1.00, 0.78, 0.66, 315, 0.46 },
  [4] = { 0.44, 0.76, 1.00, 320, 0.80 },
  [5] = { 0.96, 0.76, 0.40, 275, 0.48 },
}

local compShader = nil
local lightTex = nil
local lightBatch = nil
local lightCanvas = nil
local litCanvas = nil
local lightW, lightH = 0, 0
local litW, litH = 0, 0
local ready = false
local lastLightCount = 0

-- Zero-alloc ring-buffer for transient combat impact light flashes
local MAX_IMPACT_FLASHES = 16
local impactFlashes = {}
for i = 1, MAX_IMPACT_FLASHES do
  impactFlashes[i] = { active = false, x = 0, y = 0, radius = 0, r = 1, g = 1, b = 1, intensity = 0, life = 0, maxLife = 1 }
end
local flashCursor = 0
local lastFlashFrame = nil

-- Zero-alloc shader uniform scratch tables
local ambVec = { 0.58, 0.65, 0.78 }
local skyTintVec = { 0.80, 0.90, 1.00 }
local skyDirVec = { -0.66, -0.75 }
local hexCache = {}

local function getLightScale()
  return (love and love._os == "Android") and 0.35 or 0.50
end

local function getLightBudget()
  return (love and love._os == "Android") and 24 or 48
end

local function parseHex(hex, dr, dg, db)
  if type(hex) ~= "string" then return dr, dg, db end
  local cached = hexCache[hex]
  if cached then return cached[1], cached[2], cached[3] end
  local h = hex:gsub("#", "")
  if #h == 6 then
    local r = tonumber(h:sub(1, 2), 16)
    local g = tonumber(h:sub(3, 4), 16)
    local b = tonumber(h:sub(5, 6), 16)
    if r and g and b then
      local t = { r / 255, g / 255, b / 255 }
      hexCache[hex] = t
      return t[1], t[2], t[3]
    end
  end
  return dr, dg, db
end

local function parseColorRgb(str)
  if type(str) ~= "string" then return nil end
  local r, g, b = str:match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
  if r and g and b then
    return tonumber(r) / 255, tonumber(g) / 255, tonumber(b) / 255
  end
  return nil
end

local function bakeRadialLightTex()
  local sz = 128
  local id = love.image.newImageData(sz, sz)
  local c = (sz - 1) * 0.5
  local invR = 1 / c
  id:mapPixel(function(x, y)
    local dx = (x - c) * invR
    local dy = (y - c) * invR
    local d2 = dx * dx + dy * dy
    if d2 >= 1.0 then return 1, 1, 1, 0 end
    local edge = 1.0 - d2
    local falloff = (1.0 / (1.0 + 6.0 * d2)) * edge * edge
    return 1, 1, 1, falloff
  end)
  local img = love.graphics.newImage(id)
  img:setFilter("linear", "linear")
  img:setWrap("clamp", "clamp")
  id:release()
  return img
end

local function releaseBuffers()
  if lightCanvas then lightCanvas:release(); lightCanvas = nil end
  if litCanvas then litCanvas:release(); litCanvas = nil end
  lightW, lightH = 0, 0
  litW, litH = 0, 0
end

local function ensureLightCanvas(viewW, viewH)
  local sc = getLightScale()
  local rw = max(64, floor((viewW or 1280) * sc + 0.5))
  local rh = max(64, floor((viewH or 720) * sc + 0.5))
  if lightCanvas and lightW == rw and lightH == rh then
    return rw, rh
  end
  if lightCanvas then lightCanvas:release() end
  lightCanvas = love.graphics.newCanvas(rw, rh, { msaa = 0, dpiscale = 1 })
  lightCanvas:setFilter("linear", "linear")
  lightCanvas:setWrap("clamp", "clamp")
  lightW, lightH = rw, rh
  return rw, rh
end

local function ensureLitCanvas(pw, ph, curScene)
  pw = max(1, floor(pw))
  ph = max(1, floor(ph))
  if litCanvas and litCanvas ~= curScene and litW == pw and litH == ph then
    return litCanvas
  end
  if litCanvas and litCanvas ~= curScene then
    litCanvas:release()
  end
  litCanvas = love.graphics.newCanvas(pw, ph, { msaa = 0, dpiscale = 1 })
  litCanvas:setFilter("linear", "linear")
  litCanvas:setWrap("clamp", "clamp")
  litW, litH = pw, ph
  return litCanvas
end

function M.init()
  compShader = love.graphics.newShader("src/render/shaders/lighting_composite.glsl")
  lightTex = bakeRadialLightTex()
  lightBatch = love.graphics.newSpriteBatch(lightTex, 64, "stream")
  ready = (compShader ~= nil and lightTex ~= nil and lightBatch ~= nil)
  return ready
end

function M.isReady()
  return ready
end

function M.hasLightCanvas()
  return lightCanvas ~= nil
end

function M.getLastLightCount()
  return lastLightCount
end

function M.getBiomeProfile(theme)
  return BIOME_PROFILES[theme] or BIOME_PROFILES.CEMETERY
end

-- Zero-GC dynamic light envelope synchronized to Boss 1's 5-act crimson ritual SPAWN_INTRO
function M.getBoss1IntroLightParams(boss)
  local bl = BOSS_LIGHTS[1]
  local bx = (boss and boss.x) or 0
  local by = (boss and boss.y) or 0
  local introMax = max(1, (boss and boss.introDuration) or 360)
  local p = clamp01(1 - (((boss and boss.introTimer) or 0) / introMax))

  local ly, rad, r, g, b, intensity
  local auxX, auxY, auxRad, auxR, auxG, auxB, auxInt = 0, 0, 0, 0, 0, 0, 0

  if p < 0.18 then
    -- 1. Veias & Espelho de Sangue
    local u = seg(p, 0.00, 0.18)
    ly = by + 42
    rad = lerp(95, 165, u)
    r = lerp(0.76, 0.88, u)
    g = lerp(0.06, 0.10, u)
    b = lerp(0.11, 0.14, u)
    intensity = lerp(0.18, 0.42, u)
  elseif p < 0.38 then
    -- 2. Enxame & Casulo
    local u = seg(p, 0.18, 0.38)
    ly = by + lerp(42, 28, smoothstep(u))
    rad = lerp(165, 215, u)
    r = lerp(0.88, 0.94, u)
    g = lerp(0.10, 0.13, u)
    b = lerp(0.14, 0.16, u)
    intensity = lerp(0.42, 0.54, u)
    auxX, auxY = bx, by + 42
    auxRad = lerp(95, 130, u)
    auxR, auxG, auxB = 0.86, 0.08, 0.14
    auxInt = lerp(0.0, 0.28, smoothstep(u))
  elseif p < 0.56 then
    -- 3. Ignição Ocular + Relicário do Coração Lub-Dub
    local u = seg(p, 0.38, 0.56)
    ly = by + lerp(28, 10, smoothstep(u))
    rad = lerp(215, 255, u)
    r = lerp(0.94, 0.98, u)
    g = lerp(0.13, 0.16, u)
    b = lerp(0.16, 0.18, u)
    intensity = lerp(0.54, 0.66, u)
    auxX, auxY = bx, by + 42
    auxRad = 135
    auxR, auxG, auxB = 0.88, 0.09, 0.15
    auxInt = 0.28
    if p >= 0.405 and p <= 0.485 then
      local eyeSpike = sin(seg(p, 0.405, 0.485) * PI)
      rad = rad + 42 * eyeSpike
      intensity = min(0.84, intensity + 0.14 * eyeSpike)
      g = min(1.0, g + 0.06 * eyeSpike)
      b = min(1.0, b + 0.04 * eyeSpike)
      auxX, auxY = bx, by - 14
      auxRad = 110 * (0.6 + 0.4 * eyeSpike)
      auxR, auxG, auxB = 1.00, 0.22, 0.18
      auxInt = max(0.28, 0.40 * eyeSpike)
    end
    if p >= 0.465 and p <= 0.55 then
      local hU = seg(p, 0.465, 0.55)
      local lub = sin(clamp01(hU / 0.45) * PI)
      local dub = (hU >= 0.45) and sin(clamp01((hU - 0.45) / 0.55) * PI) or 0
      local hb = lub * 0.85 + dub * 0.60
      rad = rad + 34 * hb
      intensity = min(0.86, intensity + 0.15 * hb)
      if p > 0.485 then
        auxX, auxY = bx, by - 2
        auxRad = 128
        auxR, auxG, auxB = 1.00, 0.32, 0.14
        auxInt = max(0.28, 0.44 * hb)
      end
    end
  elseif p < 0.78 then
    -- 4. Expansão das Asas & Condensação da Foice
    local u = seg(p, 0.56, 0.78)
    ly = by + lerp(10, 0, smoothstep(u))
    local wBurst = (p >= 0.60 and p <= 0.68) and sin(seg(p, 0.60, 0.68) * PI) or 0
    local scBurst = (p >= 0.68) and sin(seg(p, 0.68, 0.78) * PI) or 0
    rad = lerp(255, 310, u) + 32 * wBurst + 22 * scBurst
    r = lerp(0.98, 1.00, u)
    g = min(1.0, lerp(0.16, 0.20, u) + 0.06 * scBurst)
    b = min(1.0, lerp(0.18, 0.20, u) + 0.04 * scBurst)
    intensity = min(0.88, lerp(0.66, 0.74, u) + 0.10 * wBurst + 0.06 * scBurst)
    auxX, auxY = bx, by + 42
    auxRad = 150
    auxR, auxG, auxB = 0.90, 0.10, 0.15
    auxInt = lerp(0.28, 0.34, u)
  elseif p < 0.85 then
    -- 5. Antecipação (contração pré-rugido)
    local u = seg(p, 0.78, 0.85)
    ly = by + lerp(0, 2, smoothstep(u))
    rad = lerp(310, 290, u)
    r = 1.00
    g = lerp(0.20, 0.17, u)
    b = lerp(0.20, 0.18, u)
    intensity = lerp(0.74, 0.72, u)
    auxX, auxY = bx, by + 42
    auxRad = lerp(150, 135, u)
    auxR, auxG, auxB = 0.90, 0.10, 0.15
    auxInt = lerp(0.34, 0.26, u)
  elseif p < 0.93 then
    -- 6. Clímax do Rugido Predatório
    local u = seg(p, 0.85, 0.93)
    local rEnv = sin(u * PI)
    ly = by + lerp(2, 0, smoothstep(u))
    rad = lerp(290, 305, u) + 85 * rEnv
    r = lerp(1.00, 0.98, u)
    g = min(1.0, lerp(0.17, 0.22, u) + 0.10 * rEnv)
    b = min(1.0, lerp(0.18, 0.22, u) + 0.04 * rEnv)
    intensity = min(0.92, lerp(0.72, 0.74, u) + 0.20 * rEnv)
    auxX, auxY = bx, by + 42
    auxRad = lerp(135, 110, u)
    auxR, auxG, auxB = 0.92, 0.12, 0.16
    auxInt = lerp(0.26, 0.08, u)
  else
    -- 7. Drenagem & Convergência Exata para BOSS_LIGHTS[1]
    local ez = smoothstep(seg(p, 0.93, 1.00))
    ly = by
    rad = lerp(305, bl[4], ez)
    r = lerp(0.98, bl[1], ez)
    g = lerp(0.22, bl[2], ez)
    b = lerp(0.22, bl[3], ez)
    intensity = lerp(0.74, bl[5], ez)
    auxX, auxY = bx, by + 42
    auxRad = 110
    auxR, auxG, auxB = 0.92, 0.12, 0.16
    auxInt = lerp(0.08, 0.0, ez)
  end

  return bx, ly, rad, r, g, b, intensity, auxX, auxY, auxRad, auxR, auxG, auxB, auxInt
end

-- Zero-GC dynamic light envelope synchronized to Boss 3's 5-act 420f SPAWN_INTRO ("O Rasgo do Véu")
function M.getBoss3IntroLightParams(boss)
  local bl = BOSS_LIGHTS[3]
  local bx = (boss and boss.x) or 0
  local by = (boss and boss.y) or 0
  local facing = ((boss and boss.facing or 1) < 0) and -1 or 1
  local portalX = bx + facing * (-12.0 * 1.80)
  local p1AuxX = bx - facing * 125
  local p1AuxY = by - 145
  local introMax = max(1, (boss and boss.introDuration) or 420)
  local p = clamp01(1 - (((boss and boss.introTimer) or 0) / introMax))

  local lx, ly, rad, r, g, b, intensity
  local auxX, auxY, auxRad, auxR, auxG, auxB, auxInt

  if p < 0.20 then
    -- Ato 1: Luz fria estreita na fenda vertical no ar (zero luz aux solta)
    local ez = smoothstep(seg(p, 0.00, 0.20))
    lx = portalX
    ly = by - 14
    rad = lerp(70, 165, ez)
    r, g, b = 0.16, 0.62, 0.70
    intensity = lerp(0.04, 0.28, ez)
    auxX, auxY, auxRad, auxR, auxG, auxB, auxInt = 0, 0, 0, 0, 0, 0, 0
  elseif p < 0.44 then
    -- Ato 2: Perfuração carmesim no topo (0.20..0.27) + talho vertical descendente (0.27..0.44)
    lx = portalX
    ly = by - 14
    if p < 0.27 then
      local u = smoothstep(seg(p, 0.20, 0.27))
      rad = lerp(165, 225, u)
      r = lerp(0.16, 0.48, u)
      g = lerp(0.62, 0.34, u)
      b = lerp(0.70, 0.42, u)
      intensity = lerp(0.28, 0.36, u)
      auxX = portalX + facing * 32
      auxY = by - 82
      auxRad = lerp(95, 165, u)
      auxR, auxG, auxB = 0.94, 0.20, 0.30
      auxInt = lerp(0.08, 0.48, u)
    else
      local u = seg(p, 0.27, 0.44)
      local ez = smoothstep(u)
      local flare = sin(seg(u, 0.0, 0.68) * PI)
      rad = lerp(225, 275, ez) + 28 * flare
      r = lerp(0.48, 0.62, ez)
      g = lerp(0.34, 0.48, ez)
      b = lerp(0.42, 0.56, ez)
      intensity = min(0.62, lerp(0.34, 0.44, ez) + 0.14 * flare)
      auxX = portalX + facing * lerp(32, 18, ez)
      auxY = lerp(by - 82, by + 95, ez)
      auxRad = lerp(165, 130, ez) + 24 * flare
      auxR = lerp(0.94, 0.20, smoothstep(seg(u, 0.55, 1.0)))
      auxG = lerp(0.20, 0.80, smoothstep(seg(u, 0.55, 1.0)))
      auxB = lerp(0.30, 0.88, smoothstep(seg(u, 0.55, 1.0)))
      auxInt = lerp(0.48, 0.22, ez) + 0.12 * flare
    end
  elseif p < 0.68 then
    -- Ato 3: Travessia do portal (luz principal acompanha portalX -> bx, aux discreta no rasgo)
    local ez = smoothstep(seg(p, 0.44, 0.68))
    lx = lerp(portalX, bx, ez)
    ly = lerp(by - 14, by - 18, ez)
    rad = lerp(275, 310, ez)
    r = lerp(0.62, bl[1], ez)
    g = lerp(0.48, bl[2], ez)
    b = lerp(0.56, bl[3], ez)
    intensity = lerp(0.44, 0.50, ez)
    auxX = portalX
    auxY = by - 20
    auxRad = lerp(130, 108, ez)
    auxR, auxG, auxB = 0.20, 0.80, 0.88
    auxInt = lerp(0.24, 0.16, ez)
  elseif p < 0.88 then
    -- Ato 4: Floreio 180° da foice + ignição em cascata das 3 lanternas
    local u = seg(p, 0.68, 0.88)
    local ez = smoothstep(u)
    local flare = sin(seg(u, 0.10, 0.90) * PI)
    local omt = 1.0 - ez
    lx = bx
    ly = lerp(by - 18, by - 14, ez)
    rad = lerp(310, 350, ez) + 36 * flare
    r = bl[1]
    g = min(0.92, bl[2] + 0.08 * flare)
    b = min(0.94, bl[3] + 0.14 * flare)
    intensity = min(0.66, lerp(0.50, 0.54, ez) + 0.12 * flare)
    auxX = omt * omt * portalX + 2 * omt * ez * (bx + facing * 30) + ez * ez * p1AuxX
    auxY = omt * omt * (by - 20) + 2 * omt * ez * (by - 190) + ez * ez * p1AuxY
    auxRad = lerp(115, 130, ez) + 26 * flare
    local toCyan = smoothstep(seg(u, 0.20, 0.85))
    auxR = lerp(0.90, 0.20, toCyan)
    auxG = lerp(0.22, 0.86, toCyan)
    auxB = lerp(0.32, 0.92, toCyan)
    auxInt = min(0.44, lerp(0.18, 0.28, ez) + 0.16 * flare)
  else
    -- Ato 5: Convergência exata ao perfil de combate P1
    local ez = smoothstep(seg(p, 0.88, 1.00))
    local wavePulse = (p <= 0.95) and sin(seg(p, 0.88, 0.95) * PI) or 0
    lx = bx
    ly = lerp(by - 14, by - 6, ez)
    rad = lerp(350, bl[4], ez) + 24 * wavePulse
    r, g, b = bl[1], bl[2], bl[3]
    intensity = min(0.64, lerp(0.54, bl[5], ez) + 0.08 * wavePulse)
    auxX = p1AuxX
    auxY = p1AuxY
    auxRad = lerp(130, 115, ez)
    auxR, auxG, auxB = 0.20, 0.86, 0.92
    auxInt = lerp(0.28, 0.22, ez)
  end

  return lx, ly, rad, r, g, b, intensity, auxX, auxY, auxRad, auxR, auxG, auxB, auxInt
end

-- Zero-GC dynamic light envelope synchronized to Boss 3's 360f 4-act DEATH_COLLAPSE
function M.getBoss3DeathLightParams(boss)
  local bl = BOSS_LIGHTS[3]
  local bx = (boss and boss.x) or 0
  local by = (boss and boss.y) or 0
  local maxT = max(1, (boss and boss.deathMaxTimer) or 360)
  local p = clamp01((boss and boss.deathProgress)
    or (1 - (((boss and boss.deathTimer) or 0) / maxT)))

  local rad, r, g, b, intensity
  if p < 0.25 then
    -- Act 1: Lantern shatter & skeletal fracture
    local u = p / 0.25
    rad = lerp(bl[4], 410, u)
    r = lerp(bl[1], 0.68, u)
    g = lerp(bl[2], 0.22, u)
    b = lerp(bl[3], 0.30, u)
    intensity = lerp(bl[5], 0.64, u) * (0.86 + 0.14 * sin(p * 92))
  elseif p < 0.55 then
    -- Act 2: Embedded colossal scythe slam & cracked skull
    local u = smoothstep((p - 0.25) / 0.30)
    local slamFlare = max(0, 1 - math.abs(p - 0.33) / 0.06) * 0.34
    rad = lerp(410, 315, u) + slamFlare * 110
    r = lerp(0.68, 0.24, u)
    g = lerp(0.22, 0.78, u)
    b = lerp(0.30, 0.84, u)
    intensity = min(0.84, lerp(0.60, 0.44, u) + slamFlare * 0.85)
  elseif p < 0.82 then
    -- Act 3: Rising soul spiral & cloak collapse
    local u = smoothstep((p - 0.55) / 0.27)
    rad = lerp(315, 245, u)
    r = lerp(0.24, 0.46, u)
    g = lerp(0.78, 0.82, u)
    b = lerp(0.84, 0.88, u)
    intensity = lerp(0.44, 0.24, u)
  else
    -- Act 4: Relic silenced & fade to 0
    local u = smoothstep((p - 0.82) / 0.18)
    rad = lerp(245, 145, u)
    r, g, b = 0.32, 0.68, 0.76
    intensity = lerp(0.24, 0.0, u)
  end

  return bx, by, rad, r, g, b, intensity
end

-- Zero-GC dynamic light envelope synchronized to Boss 1's 300f DEATH_COLLAPSE
function M.getBoss1DeathLightParams(boss)
  local bl = BOSS_LIGHTS[1]
  local bx = (boss and boss.x) or 0
  local by = (boss and boss.y) or 0
  local p = clamp01((boss and boss.deathProgress)
    or (1 - (((boss and boss.deathTimer) or 0) / max(1, (boss and boss.deathMaxTimer) or 300))))

  local rad, r, g, b, intensity
  if p < 0.20 then
    local u = p / 0.20
    rad = lerp(bl[4], 340, u)
    intensity = lerp(bl[5], 0.94, u) * (0.86 + 0.14 * sin(p * 85))
    r, g, b = 1.00, 0.18, 0.30
  elseif p < 0.45 then
    local u = smoothstep((p - 0.20) / 0.25)
    rad = lerp(340, 240, u)
    intensity = lerp(0.94, 0.46, u)
    r = lerp(1.00, 0.72, u)
    g = lerp(0.18, 0.10, u)
    b = lerp(0.30, 0.22, u)
  else
    local u = smoothstep((p - 0.45) / 0.55)
    rad = lerp(240, 160, u)
    intensity = lerp(0.46, 0.0, u)
    r, g, b = 0.72, 0.10, 0.22
  end
  return bx, by, rad, r, g, b, intensity
end

-- Zero-GC dynamic light envelope synchronized to Boss 2's 420f 4-act DEATH_COLLAPSE (+1s full burial)
function M.getBoss2DeathLightParams(boss)
  local bx = (boss and boss.x) or 0
  local by = (boss and boss.y) or 0
  local maxT = max(1, (boss and boss.deathMaxTimer) or 420)
  local pRaw = clamp01((boss and boss.deathProgress)
    or (1 - (((boss and boss.deathTimer) or 0) / maxT)))
  local ef = pRaw * maxT
  local p = min(0.7805, ef / 360)

  local rad, r, g, b, intensity
  if ef < 79 then
    local u = p / 0.22
    rad = lerp(260, 340, u)
    r = 1.00
    g = lerp(0.76, 0.56, u)
    b = lerp(0.36, 0.24, u)
    intensity = lerp(0.72, 0.94, u) * (0.82 + 0.18 * sin(p * 110))
  elseif ef < 180 then
    local u = smoothstep((p - 0.22) / 0.28)
    rad = lerp(310, 215, u)
    r = lerp(1.00, 0.72, u)
    g = lerp(0.62, 0.60, u)
    b = lerp(0.26, 0.50, u)
    intensity = lerp(0.62, 0.28, u)
  elseif ef < 281 then
    local u = smoothstep((p - 0.50) / 0.28)
    -- Brief slam flare at ef=198f + solitary bell-toll pulse at ef=238f
    local slamFlare = max(0, 1 - math.abs(p - 0.55) / 0.065) * 0.56
    local bellPulse = max(0, 1 - math.abs(p - 0.661) / 0.055) * 0.26
    rad = lerp(260, 185, u)
    r = lerp(0.96, 0.68, u)
    g = lerp(0.70, 0.76, u)
    b = lerp(0.34, 0.86, u)
    intensity = min(1.0, lerp(0.32, 0.22, u) + slamFlare + bellPulse)
  else
    local u = smoothstep(clamp01((ef - 281) / max(1, maxT - 281)))
    local mistGlow = max(0, 1 - math.abs(ef - 360) / 42) * 0.14
    rad = lerp(185, 120, u) + mistGlow * 120
    r, g, b = lerp(0.68, 0.74, mistGlow * 4), lerp(0.76, 0.84, mistGlow * 4), lerp(0.86, 0.92, mistGlow * 4)
    intensity = lerp(0.22, 0.0, u) + mistGlow
  end
  return bx, by, rad, r, g, b, intensity
end

-- Zero-GC dynamic light envelope synchronized to Boss 5's 390f 4-act DEATH_COLLAPSE & sand->ash turn
function M.getBoss5DeathLightParams(boss)
  local bx = (boss and (boss.deathAnchorX or boss.x)) or 0
  local by = (boss and (boss.deathAnchorY or boss.y)) or 0
  local isP2 = boss and (boss.phase == 2 or (boss.morphProgress or 0) >= 0.5 or boss.isEnraged) or false
  local maxT = max(1, (boss and boss.deathMaxTimer) or 390)
  local p = clamp01((boss and boss.deathProgress) or (1 - (((boss and boss.deathTimer) or 0) / maxT)))
  local ds = boss and boss.deathStorm
  local lightBoost = (ds and (ds.lightningFrac or 0) or 0) * 0.42

  local baseR = isP2 and 0.28 or 1.00
  local baseG = isP2 and 0.94 or 0.78
  local baseB = isP2 and 0.44 or 0.36
  local rad, r, g, b, intensity
  if p < 0.215 then
    local u = p / 0.215
    rad = lerp(260, 340, u)
    r, g, b = baseR, baseG, baseB
    intensity = lerp(0.55, 0.92, u) * (0.88 + 0.12 * sin(p * 78))
  elseif p < 0.477 then
    local u = smoothstep((p - 0.215) / 0.262)
    rad = lerp(340, 260, u)
    r, g, b = baseR, baseG, baseB
    intensity = lerp(0.92, 0.48, u)
  elseif p < 0.738 then
    local u = smoothstep((p - 0.477) / 0.261)
    rad = lerp(260, 210, u)
    r = lerp(baseR, 1.00, u)
    g = lerp(baseG, 0.54, u)
    b = lerp(baseB, 0.24, u)
    intensity = min(1.0, lerp(0.48, 0.46, u) + lightBoost)
  else
    local u = smoothstep((p - 0.738) / 0.262)
    rad = lerp(210, 155, u)
    r, g, b = 1.00, 0.56, 0.24
    intensity = lerp(0.46, 0.16, u)
  end
  return bx, by, rad, r, g, b, intensity
end

-- Zero-GC dynamic light envelope synchronized to Boss 1's MIST_DASH sequence
function M.getBoss1MistLightParams(boss)
  local bl = BOSS_LIGHTS[1]
  local bx = (boss and boss.x) or 0
  local by = (boss and boss.y) or 0
  local st = boss and boss.actionState
  local enr = boss and (not not boss.isEnraged) or false

  if st == "WINDUP" and boss.currentSkill == "MIST_DASH" then
    local aim = boss.aimAngle or (((boss.facing or 1) >= 0) and 0 or PI)
    local wp = clamp01((boss.mistWindupProgress ~= nil) and boss.mistWindupProgress
      or (1 - (boss.actionTimer or 0) / max(1, boss.mistWindupDuration or 32)))
    local ca, sa = cos(aim), sin(aim)
    return bx + ca * (18 * wp), by + sa * (18 * wp), lerp(bl[4], 245, wp),
      1.00, 0.20, 0.30, lerp(bl[5], 0.86, wp),
      bx + ca * 65, by + sa * 65, 125, 0.96, 0.16, 0.26, 0.28 * wp
  elseif st == "MIST_DASH" or (boss and boss.mistState == "DASHING") then
    local ang = (boss and boss.mistAngle) or ((((boss and boss.facing) or 1) >= 0) and 0 or PI)
    local ca, sa = cos(ang), sin(ang)
    return bx + ca * 44, by + sa * 44, enr and 268 or 238,
      1.00, enr and 0.28 or 0.16, enr and 0.24 or 0.28, enr and 0.88 or 0.78,
      bx - ca * 68, by - sa * 68, 175, 0.76, 0.08, 0.20, enr and 0.44 or 0.34
  elseif st == "MIST_DASH_PAUSE" or (boss and boss.mistState == "PIVOT") then
    local newAng = (boss and boss.aimAngle) or ((((boss and boss.facing) or 1) >= 0) and 0 or PI)
    local pp = clamp01((boss.mistPauseProgress ~= nil) and boss.mistPauseProgress
      or (1 - (boss.actionTimer or 0) / max(1, boss.mistPauseDuration or 16)))
    local ca, sa = cos(newAng), sin(newAng)
    return bx, by, 260 + 28 * sin(pp * PI),
      1.00, 0.24, 0.34, 0.82,
      bx + ca * 52, by + sa * 52, 132, 0.98, 0.20, 0.30, 0.32 * pp
  elseif st == "MIST_BRAKE" then
    local bp = clamp01((boss.mistBrakeProgress ~= nil) and boss.mistBrakeProgress
      or (1 - (boss.actionTimer or 0) / max(1, boss.mistBrakeDuration or 20)))
    if bp < 0.70 then
      local u = bp / 0.70
      return bx, by, lerp(240, 290, u), 0.98, 0.22, 0.34, lerp(0.68, 0.82, u), 0, 0, 0, 0, 0, 0, 0
    else
      local clx = clamp01((bp - 0.70) / 0.30)
      return bx, by, lerp(290, 345, clx),
        1.00, lerp(0.24, 0.48, clx), lerp(0.34, 0.26, clx), lerp(0.82, 0.96, clx),
        0, 0, 0, 0, 0, 0, 0
    end
  end

  return bx, by, bl[4], bl[1], bl[2], bl[3], bl[5], 0, 0, 0, 0, 0, 0, 0
end

-- Zero-GC dynamic light envelope synchronized to Boss 2's 5-act tectonic SPAWN_INTRO
function M.getBoss2IntroLightParams(boss)
  local bl = BOSS_LIGHTS[2]
  local bx = (boss and boss.x) or 0
  local by = (boss and boss.y) or 0
  local introMax = max(1, (boss and boss.introDuration) or 360)
  local p = clamp01(1 - (((boss and boss.introTimer) or 0) / introMax))

  local ly, rad, r, g, b, intensity
  local auxX, auxY, auxRad, auxR, auxG, auxB, auxInt = 0, 0, 0, 0, 0, 0, 0

  if p < 0.18 then
    local u = seg(p, 0.00, 0.18)
    ly = by + 56
    rad = lerp(95, 165, u)
    r, g, b = 1.00, lerp(0.44, 0.50, u), lerp(0.14, 0.16, u)
    intensity = lerp(0.18, 0.40, u)
  elseif p < 0.36 then
    local u = seg(p, 0.18, 0.36)
    ly = by + 54
    rad = lerp(165, 205, u)
    r, g, b = 1.00, lerp(0.50, 0.56, u), lerp(0.16, 0.20, u)
    intensity = lerp(0.40, 0.52, u)
  elseif p < 0.50 then
    local u = seg(p, 0.36, 0.50)
    ly = by + lerp(54, 46, u)
    rad = lerp(205, 235, u)
    r, g, b = 1.00, lerp(0.56, 0.64, u), lerp(0.20, 0.26, u)
    intensity = lerp(0.52, 0.62, u)
    if p >= 0.41 and p <= 0.49 then
      local eyeSpike = sin(seg(p, 0.41, 0.49) * PI)
      rad = rad + 45 * eyeSpike
      intensity = min(1.0, intensity + 0.22 * eyeSpike)
      g = min(1.0, g + 0.16 * eyeSpike)
      b = min(1.0, b + 0.16 * eyeSpike)
      auxX, auxY = bx, by + 46
      auxRad = 110 * (0.6 + 0.4 * eyeSpike)
      auxR, auxG, auxB = 1.00, 0.90, 0.52
      auxInt = 0.50 * eyeSpike
    end
  elseif p < 0.74 then
    local u = seg(p, 0.50, 0.74)
    ly = by + lerp(46, 12, smoothstep(u))
    local brk = (p >= 0.70) and sin(seg(p, 0.70, 0.74) * PI) or 0
    rad = lerp(235, 300, u) + 26 * brk
    r, g, b = 1.00, lerp(0.64, 0.72, u), lerp(0.26, 0.34, u)
    intensity = lerp(0.62, 0.74, u) + 0.08 * brk
    auxX, auxY = bx, by + 56
    auxRad = 145
    auxR, auxG, auxB = 1.00, 0.46, 0.14
    auxInt = 0.34
  elseif p < 0.87 then
    local u = seg(p, 0.74, 0.87)
    ly = by + lerp(12, 0, smoothstep(u))
    rad = lerp(300, 315, u)
    r, g, b = 1.00, lerp(0.72, 0.76, u), lerp(0.34, 0.40, u)
    intensity = lerp(0.74, 0.70, u)
    auxX, auxY = bx, by + 56
    auxRad = 140
    auxR, auxG, auxB = 1.00, 0.46, 0.14
    auxInt = lerp(0.34, 0.26, u)
  elseif p < 0.93 then
    local u = seg(p, 0.87, 0.93)
    local rEnv = sin(u * PI)
    ly = by
    rad = lerp(315, 290, u) + 75 * rEnv
    r, g, b = 1.00, 0.76 + 0.10 * rEnv, 0.40 + 0.12 * rEnv
    intensity = min(1.0, lerp(0.70, 0.58, u) + 0.30 * rEnv)
    auxX, auxY = bx, by + 56
    auxRad = lerp(140, 110, u)
    auxR, auxG, auxB = 1.00, 0.46, 0.14
    auxInt = lerp(0.26, 0.06, u)
  else
    local ez = smoothstep(seg(p, 0.93, 1.00))
    ly = by
    rad = lerp(290, bl[4], ez)
    r, g, b = bl[1], lerp(0.76, bl[2], ez), lerp(0.40, bl[3], ez)
    intensity = lerp(0.58, bl[5], ez)
    auxX, auxY = bx, by + 56
    auxRad = 110
    auxR, auxG, auxB = 1.00, 0.46, 0.14
    auxInt = lerp(0.06, 0.0, ez)
  end

  return bx, ly, rad, r, g, b, intensity, auxX, auxY, auxRad, auxR, auxG, auxB, auxInt
end

-- Zero-GC dynamic light envelope synchronized to Boss 5 (Apófis) Act 0 approach + 4-act sand breach SPAWN_INTRO
function M.getBoss5IntroLightParams(boss)
  local bl = BOSS_LIGHTS[5]
  local act, classicP, approachP = apophisIntro.getBossActInfo(boss)
  local hasApproach = boss and boss.introDuration and boss.introDuration > apophisIntro.CLASSIC_DURATION and boss.introBreachX ~= nil
  local bx = hasApproach and boss.introBreachX or ((boss and boss.x) or 0)
  local by = hasApproach and boss.introBreachY or ((boss and boss.y) or 0)

  if act == 0 then
    local u = smoothstep(seg(approachP, apophisIntro.PAN_OUT_END, 1.0))
    return bx, by + 58, lerp(80, 105, u), 0.98, 0.60, 0.24, lerp(0.0, 0.16, u), 0, 0, 0, 0, 0, 0, 0
  end

  local p = classicP
  local ly, rad, r, g, b, intensity
  local auxX, auxY, auxRad, auxR, auxG, auxB, auxInt = 0, 0, 0, 0, 0, 0, 0

  if p < 0.25 then
    -- Act 1: subterranean amber tremor converging at crater mouth
    local u = seg(p, 0.00, 0.25)
    ly = by + 58
    rad = lerp(105, 185, u)
    r, g, b = 0.98, lerp(0.60, 0.70, u), lerp(0.24, 0.32, u)
    intensity = lerp(0.16, 0.42, u)
  elseif p < 0.56 then
    -- Act 2: explosive vertical drill breach rising from crater
    local u = seg(p, 0.25, 0.56)
    local burst = (p <= 0.35) and sin(seg(p, 0.25, 0.35) * PI) or 0
    ly = by + lerp(58, -28, smoothstep(u))
    rad = lerp(185, 290, u) + 46 * burst
    r = 1.00
    g = min(1.0, lerp(0.70, 0.80, u) + 0.12 * burst)
    b = min(1.0, lerp(0.32, 0.44, u) + 0.10 * burst)
    intensity = min(0.84, lerp(0.42, 0.62, u) + 0.26 * burst)
    auxX, auxY = bx, by + 58
    auxRad = 150
    auxR, auxG, auxB = 0.92, 0.56, 0.22
    auxInt = 0.28
  elseif p < 0.84 then
    -- Act 3: anticipation recoil -> 4-jaw star roar peak
    local rPeak = (p >= 0.64 and p <= 0.80) and sin(seg(p, 0.64, 0.80) * PI) or 0
    local u = seg(p, 0.56, 0.84)
    ly = by + lerp(-28, -16, smoothstep(u))
    rad = lerp(290, 300, u) + 75 * rPeak
    r = lerp(1.00, 0.98, u)
    g = min(1.0, lerp(0.80, 0.78, u) + 0.10 * rPeak)
    b = min(1.0, lerp(0.44, 0.42, u) + 0.12 * rPeak)
    intensity = min(0.86, lerp(0.62, 0.58, u) + 0.28 * rPeak)
    auxX, auxY = bx, by + 58
    auxRad = lerp(150, 120, u)
    auxR, auxG, auxB = 0.94, 0.58, 0.24
    auxInt = lerp(0.28, 0.14, u)
  else
    -- Act 4: smooth convergence straight to BOSS_LIGHTS[5]
    local ez = smoothstep(seg(p, 0.84, 1.00))
    ly = by + lerp(-16, 0, ez)
    rad = lerp(300, bl[4], ez)
    r = lerp(0.98, bl[1], ez)
    g = lerp(0.78, bl[2], ez)
    b = lerp(0.42, bl[3], ez)
    intensity = lerp(0.58, bl[5], ez)
    auxX, auxY = bx, by + 58
    auxRad = 120
    auxR, auxG, auxB = 0.94, 0.58, 0.24
    auxInt = lerp(0.14, 0.0, ez)
  end

  return bx, ly, rad, r, g, b, intensity, auxX, auxY, auxRad, auxR, auxG, auxB, auxInt
end

local function getBoss5PhaseMorph(world)
  if not world then return 0.0 end
  local boss = world.currentBoss
  if not boss or boss.dead or boss.bossId ~= 5 then return 0.0 end
  local m = boss.morphProgress
  if m == nil then
    m = (boss.phase == 2 or boss.isEnraged) and 1.0 or 0.0
  end
  m = clamp01(m)
  if m <= 0.001 then return 0.0 end
  if boss.actionState == "DEATH_COLLAPSE" then
    local dp = clamp01(boss.deathProgress or 0)
    if dp > 0.60 then
      m = m * (1.0 - smoothstep(seg(dp, 0.60, 0.85)))
    end
  end
  return m
end
M.getBoss5PhaseMorph = getBoss5PhaseMorph

local function getBoss3PhaseWeights(world)
  local boss = world and world.currentBoss
  if not boss or boss.dead or boss.bossId ~= 3 then return 0.0, 0.0 end
  local pc = boss.phaseCinematic
  local w2, w3 = 0.0, 0.0
  if boss.isPhase3 then
    w3 = 1.0
  elseif pc and pc.phase == 3 then
    w3 = clamp01(pc.morphProgress or 0.0)
    w2 = boss.isEnraged and (1.0 - w3) or 0.0
  elseif boss.isEnraged then
    w2 = 1.0
  elseif pc and pc.phase == 2 then
    w2 = clamp01(pc.morphProgress or 0.0)
  end
  if boss.actionState == "DEATH_COLLAPSE" then
    local dp = clamp01(boss.deathProgress or 0.0)
    if dp > 0.65 then
      local fade = 1.0 - smoothstep(seg(dp, 0.65, 0.95))
      w2 = w2 * fade
      w3 = w3 * fade
    end
  end
  return w2, w3
end
M.getBoss3PhaseWeights = getBoss3PhaseWeights

function M.getActiveLightingParams(world)
  local prevTheme, curTheme, prog = environment.getTransitionState()
  local pA = BIOME_PROFILES[prevTheme] or BIOME_PROFILES.CEMETERY
  local pB = BIOME_PROFILES[curTheme] or BIOME_PROFILES.CEMETERY
  local t = (prog ~= nil) and max(0, min(1, prog)) or 1.0
  t = t * t * (3 - 2 * t)
  local ar = pA.ambient[1] + (pB.ambient[1] - pA.ambient[1]) * t
  local ag = pA.ambient[2] + (pB.ambient[2] - pA.ambient[2]) * t
  local ab = pA.ambient[3] + (pB.ambient[3] - pA.ambient[3]) * t
  local sr = pA.skyTint[1] + (pB.skyTint[1] - pA.skyTint[1]) * t
  local sg = pA.skyTint[2] + (pB.skyTint[2] - pA.skyTint[2]) * t
  local sb = pA.skyTint[3] + (pB.skyTint[3] - pA.skyTint[3]) * t
  local dx = pA.skyDir[1] + (pB.skyDir[1] - pA.skyDir[1]) * t
  local dy = pA.skyDir[2] + (pB.skyDir[2] - pA.skyDir[2]) * t
  local dLen = sqrt(dx * dx + dy * dy)
  if dLen > 0.001 then
    dx, dy = dx / dLen, dy / dLen
  else
    dx, dy = -0.66, -0.75
  end
  local skyGrad = pA.skyGrad + (pB.skyGrad - pA.skyGrad) * t
  local litBoost = pA.litBoost + (pB.litBoost - pA.litBoost) * t
  local contrast = pA.contrast + (pB.contrast - pA.contrast) * t
  local sat = pA.saturation + (pB.saturation - pA.saturation) * t

  local swWeight = 0.0
  if curTheme == "SANDWORM" and prevTheme == "SANDWORM" then
    swWeight = 1.0
  elseif curTheme == "SANDWORM" then
    swWeight = t
  elseif prevTheme == "SANDWORM" then
    swWeight = 1.0 - t
  end
  if swWeight > 0.001 and world then
    local pm = smoothstep(getBoss5PhaseMorph(world)) * swWeight
    if pm > 0.001 then
      local p2 = SANDWORM_P2_PROFILE
      ar = lerp(ar, p2.ambient[1], pm)
      ag = lerp(ag, p2.ambient[2], pm)
      ab = lerp(ab, p2.ambient[3], pm)
      sr = lerp(sr, p2.skyTint[1], pm)
      sg = lerp(sg, p2.skyTint[2], pm)
      sb = lerp(sb, p2.skyTint[3], pm)
      skyGrad  = lerp(skyGrad,  p2.skyGrad,    pm)
      litBoost = lerp(litBoost, p2.litBoost,   pm)
      contrast = lerp(contrast, p2.contrast,   pm)
      sat      = lerp(sat,      p2.saturation, pm)
    end
  end

  local reaperWeight = 0.0
  if curTheme == "REAPER" and prevTheme == "REAPER" then
    reaperWeight = 1.0
  elseif curTheme == "REAPER" then
    reaperWeight = t
  elseif prevTheme == "REAPER" then
    reaperWeight = 1.0 - t
  end
  if reaperWeight > 0.001 and world then
    local rw2, rw3 = getBoss3PhaseWeights(world)
    local pm2 = smoothstep(rw2) * reaperWeight
    local pm3 = smoothstep(rw3) * reaperWeight
    if pm2 > 0.001 then
      local p2 = REAPER_P2_PROFILE
      ar = lerp(ar, p2.ambient[1], pm2)
      ag = lerp(ag, p2.ambient[2], pm2)
      ab = lerp(ab, p2.ambient[3], pm2)
      sr = lerp(sr, p2.skyTint[1], pm2)
      sg = lerp(sg, p2.skyTint[2], pm2)
      sb = lerp(sb, p2.skyTint[3], pm2)
      skyGrad  = lerp(skyGrad,  p2.skyGrad,    pm2)
      litBoost = lerp(litBoost, p2.litBoost,   pm2)
      contrast = lerp(contrast, p2.contrast,   pm2)
      sat      = lerp(sat,      p2.saturation, pm2)
    end
    if pm3 > 0.001 then
      local p3 = REAPER_P3_PROFILE
      ar = lerp(ar, p3.ambient[1], pm3)
      ag = lerp(ag, p3.ambient[2], pm3)
      ab = lerp(ab, p3.ambient[3], pm3)
      sr = lerp(sr, p3.skyTint[1], pm3)
      sg = lerp(sg, p3.skyTint[2], pm3)
      sb = lerp(sb, p3.skyTint[3], pm3)
      skyGrad  = lerp(skyGrad,  p3.skyGrad,    pm3)
      litBoost = lerp(litBoost, p3.litBoost,   pm3)
      contrast = lerp(contrast, p3.contrast,   pm3)
      sat      = lerp(sat,      p3.saturation, pm3)
    end
  end

  return ar, ag, ab, sr, sg, sb, dx, dy, skyGrad, litBoost, contrast, sat
end

function M.clearFlashes()
  for i = 1, MAX_IMPACT_FLASHES do
    impactFlashes[i].active = false
    impactFlashes[i].life = 0
  end
  flashCursor = 0
  lastFlashFrame = nil
end

function M.addImpactFlash(x, y, radius, r, g, b, intensity, durationFrames)
  if not ready or not x or not y then return end
  local gq = package.loaded["src.core.graphicsQuality"]
  if gq and gq.isDynamicLightingEnabled and not gq.isDynamicLightingEnabled() then
    return
  end
  local slot = nil
  for i = 1, MAX_IMPACT_FLASHES do
    if not impactFlashes[i].active then
      slot = impactFlashes[i]
      break
    end
  end
  if not slot then
    flashCursor = (flashCursor % MAX_IMPACT_FLASHES) + 1
    slot = impactFlashes[flashCursor]
  end
  local dur = max(1, durationFrames or 10)
  slot.active = true
  slot.x = x
  slot.y = y
  slot.radius = max(8, radius or 100)
  slot.r = min(1.0, max(0.0, r or 1.0))
  slot.g = min(1.0, max(0.0, g or 1.0))
  slot.b = min(1.0, max(0.0, b or 1.0))
  slot.intensity = min(1.0, max(0.0, intensity or 0.5))
  slot.life = dur
  slot.maxLife = dur
end

function M.resize(_w, _h)
  releaseBuffers()
end

function M.onLowMemory()
  releaseBuffers()
  M.clearFlashes()
end

local function collectLights(world, player, cam, fc)
  lightBatch:clear()
  local budget = getLightBudget()
  local count = 0
  local vL = cam.x - 80
  local vR = cam.x + (cam.camViewW or cam.viewW or 1280) + 80
  local vT = cam.y - 80
  local vB = cam.y + (cam.camViewH or cam.viewH or 720) + 80

  local function pushLight(x, y, radius, r, g, b, intensity)
    if count >= budget or not x or not y or radius <= 4 or intensity <= 0.01 then return end
    if x + radius < vL or x - radius > vR or y + radius < vT or y - radius > vB then return end
    local a = min(1.0, max(0.0, intensity))
    lightBatch:setColor(min(1.0, max(0.0, r)), min(1.0, max(0.0, g)), min(1.0, max(0.0, b)), a)
    local sc = radius / 64.0
    lightBatch:add(x, y, 0, sc, sc, 64, 64)
    count = count + 1
  end

  -- 1. Active Hero + Aura / Ult / Dash Boosts + Orbital Tomes + Death Spotlight
  local isDying = deathAnimation.isActive(world)
  local isGameOver = (world.isGameOver == true)
  local dSeq = world.deathSeq
  local evapP = isDying and (dSeq and dSeq.evaporateProgress or 0) or (isGameOver and 1.0 or 0)
  local heroVis = max(0, min(1, 1 - evapP))
  if (isDying or isGameOver) and player then
    local phase = (dSeq and dSeq.phase) or "DONE"
    if phase == "SWARM" then
      local pulse = 0.42 + 0.12 * sin(fc * 0.22)
      pushLight(player.x, player.y + 4, 158, 0.96, 0.28, 0.24, pulse)
    elseif phase == "TRANSITION" then
      local flash = (dSeq and dSeq.transitionFlash) or 0
      pushLight(player.x, player.y + 4, 210, 0.98, 0.34, 0.28, 0.56 + flash * 0.36)
    else
      -- Crisp lunar sepulchral spotlight over the exposed skeleton & fallen weapon
      local skelVis = deathAnimation.isSkeletonVisible(world)
      if skelVis then
        pushLight(player.x + (player.facing or 1) * 6, player.y + 6, 178, 0.88, 0.84, 0.96, 0.62)
      else
        pushLight(player.x, player.y + 4, 165, 0.92, 0.56, 0.48, 0.48)
      end
    end
  end
  local heroFocusMul = 1.0
  local heroRadMul = 1.0
  local activeBossForFocus = world.currentBoss
  if activeBossForFocus and not activeBossForFocus.dead and activeBossForFocus.actionState == "SPAWN_INTRO" then
    if activeBossForFocus.bossId == 1 then
      heroFocusMul = vampireLordIntro.getHeroFocusAttenuation(activeBossForFocus)
      heroRadMul = 0.72 + 0.28 * heroFocusMul
    elseif activeBossForFocus.bossId == 3 then
      heroFocusMul = supremeReaperIntro.getHeroFocusAttenuation(activeBossForFocus)
      heroRadMul = 0.72 + 0.28 * heroFocusMul
    end
  end

  if player and not isDying and not isGameOver and heroVis > 0.02 then
    local hk = player.characterKey or "KNIGHT"
    local hl = HERO_LIGHTS[hk] or HERO_LIGHTS.KNIGHT
    local hr, hg, hb, hRad, hInt = hl[1], hl[2], hl[3], hl[4], hl[5]
    local pulse = 1.0 + sin(fc * 0.07) * 0.045
    hRad = hRad * pulse
    if (player.auraLvl or 0) > 0 or player.evolvedAura then
      local evo = player.evolvedAura
      hRad = hRad + (evo and 85 or 35) + min(45, (player.auraLvl or 0) * 10)
      hInt = hInt + (evo and 0.22 or 0.10) + ((player.auraTickFlash or 0) * 0.25)
    end
    if (player.dashDuration or 0) > 0 then
      hRad = hRad + 48; hInt = hInt + 0.20
    elseif (player.ignisBeamTimer or 0) > 0 then
      hRad = hRad + 78; hInt = hInt + 0.34; hr, hg, hb = 1.0, 0.62, 0.22
      local maxT = player.ignisBeamMax or 144
      local age = maxT - player.ignisBeamTimer
      if age >= 14 and age < (maxT - 10) then
        local ang = player.ignisBeamAngle or 0
        local ca, sa = cos(ang), sin(ang)
        local ox = player.x + ca * 16
        local oy = player.y - 16 + sa * 12
        for fi = 1, #BEAM_LIGHT_FRACS do
          local frac = BEAM_LIGHT_FRACS[fi]
          pushLight(ox + ca * (540 * frac), oy + sa * (540 * frac), 118, 1.0, 0.68, 0.28, 0.42 * heroVis)
        end
      end
    elseif (player.ignisDashDuration or 0) > 0 then
      hRad = hRad + 65; hInt = hInt + 0.28; hr, hg, hb = 1.0, 0.56, 0.18
    elseif (player.berserkTimer or 0) > 0 then
      hRad = hRad + 40; hInt = hInt + 0.18; hr, hg, hb = 1.0, 0.38, 0.22
    elseif (player.alchemistSkillTimer or 0) > 0 then
      hRad = hRad + 46; hInt = hInt + 0.20; hr, hg, hb = 0.72, 0.48, 1.0
    elseif (player.invisTimer or 0) > 0 then
      hInt = hInt * 0.72; hr, hg, hb = 0.58, 0.74, 1.0
    end
    pushLight(player.x, player.y, hRad * heroRadMul, hr, hg, hb, hInt * heroVis * heroFocusMul)

    local orbCount = player.orbitals or 0
    if orbCount > 0 then
      local isEvoOrb = not not player.evolvedOrbitals
      local orbDist = isEvoOrb and 88 or 72
      local baseAng = player.orbitalAngle or (fc * 0.04)
      local orR, orG, orB = isEvoOrb and 1.0 or 0.36, isEvoOrb and 0.84 or 0.74, isEvoOrb and 0.32 or 1.0
      local drawOrbs = min(orbCount, 3)
      for k = 0, drawOrbs - 1 do
        local a = baseAng + k * (TAU / orbCount)
        pushLight(player.x + cos(a) * orbDist, player.y + sin(a) * orbDist, isEvoOrb and 78 or 60, orR, orG, orB, (isEvoOrb and 0.38 or 0.28) * heroVis * heroFocusMul)
      end
    end
  end

  -- 2. Active Boss + Abyss Arena Core
  local boss = world.currentBoss
  if boss and not boss.dead and ((boss.hp or 1) > 0 or ((boss.bossId == 1 or boss.bossId == 2 or boss.bossId == 3 or boss.bossId == 5) and boss.actionState == "DEATH_COLLAPSE")) then
    local bid = boss.bossId or 1
    local bl = BOSS_LIGHTS[bid] or BOSS_LIGHTS[1]
    local br, bg, bb, bRad, bInt = bl[1], bl[2], bl[3], bl[4], bl[5]
    local bLightX, bLightY = boss.x, boss.y
    local auxX, auxY, auxRad, auxR, auxG, auxB, auxInt = 0, 0, 0, 0, 0, 0, 0
    if bid == 1 then
      if boss.actionState == "SPAWN_INTRO" then
        bLightX, bLightY, bRad, br, bg, bb, bInt, auxX, auxY, auxRad, auxR, auxG, auxB, auxInt = M.getBoss1IntroLightParams(boss)
      elseif boss.actionState == "DEATH_COLLAPSE" then
        bLightX, bLightY, bRad, br, bg, bb, bInt = M.getBoss1DeathLightParams(boss)
      elseif (boss.actionState == "WINDUP" and boss.currentSkill == "MIST_DASH")
        or boss.actionState == "MIST_DASH" or boss.mistState == "DASHING"
        or boss.actionState == "MIST_DASH_PAUSE" or boss.mistState == "PIVOT"
        or boss.actionState == "MIST_BRAKE" then
        bLightX, bLightY, bRad, br, bg, bb, bInt, auxX, auxY, auxRad, auxR, auxG, auxB, auxInt = M.getBoss1MistLightParams(boss)
      end
    elseif bid == 3 then
      if boss.actionState == "SPAWN_INTRO" then
        bLightX, bLightY, bRad, br, bg, bb, bInt, auxX, auxY, auxRad, auxR, auxG, auxB, auxInt = M.getBoss3IntroLightParams(boss)
      elseif boss.actionState == "DEATH_COLLAPSE" then
        bLightX, bLightY, bRad, br, bg, bb, bInt = M.getBoss3DeathLightParams(boss)
      elseif boss.isVulnerable or boss.actionState == "RECOVERY" then
        br, bg, bb = 0.56, 0.58, 0.60
        bRad = 195
        bInt = 0.28
      elseif boss.isPhase3 then
        -- P3: ouro-relicário no Trono + carmesim arterial no crânio/tórax
        bLightX = boss.x
        bLightY = boss.y - 10
        bRad = 345
        br, bg, bb = 0.96, 0.74, 0.36
        bInt = 0.52
        auxX = boss.x
        auxY = boss.y - 42
        auxRad = 175
        auxR, auxG, auxB = 0.90, 0.18, 0.26
        auxInt = 0.34
      elseif boss.isEnraged then
        -- P2: carmesim-sombria no peito + recorte frio-prata no topo do capuz/foice
        bLightX = boss.x
        bLightY = boss.y - 12
        bRad = 285
        br, bg, bb = 0.84, 0.22, 0.30
        bInt = 0.42
        auxX = boss.x - (boss.facing or 1) * 55
        auxY = boss.y - 115
        auxRad = 150
        auxR, auxG, auxB = 0.66, 0.74, 0.84
        auxInt = 0.24
      else
        -- P1: warm-neutral body fill compensating REAPER cyan ambient + cyan aux light strictly on outer blade tip
        bLightX = boss.x
        bLightY = boss.y - 6
        bRad = 315
        bInt = 0.46
        auxX = boss.x - (boss.facing or 1) * 125
        auxY = boss.y - 145
        auxRad = 115
        auxR, auxG, auxB = 0.20, 0.86, 0.92
        auxInt = 0.22
      end
    elseif bid == 2 then
      if boss.actionState == "SPAWN_INTRO" then
        bLightX, bLightY, bRad, br, bg, bb, bInt, auxX, auxY, auxRad, auxR, auxG, auxB, auxInt = M.getBoss2IntroLightParams(boss)
      elseif boss.actionState == "DEATH_COLLAPSE" then
        bLightX, bLightY, bRad, br, bg, bb, bInt = M.getBoss2DeathLightParams(boss)
      elseif boss.isVulnerable then
        br, bg, bb = 0.76, 0.82, 0.90
        bRad = bRad * 0.78
        bInt = bInt * 0.64
      elseif boss.actionState == "CHANNELING_CATACLYSM" then
        br, bg, bb = 1.00, 0.52, 0.24
        bRad = bRad * 1.30
        bInt = min(1.0, bInt * 1.64)
      elseif boss.isPhase3 then
        br, bg, bb = 1.00, 0.48, 0.28
        bRad = bRad * 1.20
        bInt = bInt * 1.45
      elseif boss.isEnraged then
        br, bg, bb = 1.00, 0.66, 0.36
        bRad = bRad * 1.10
        bInt = bInt * 1.23
      end
    end
    local bp = 1.0 + sin(fc * 0.09) * 0.08
    if bid ~= 5 then
      if bInt > 0.005 then
        pushLight(bLightX, bLightY, bRad * bp, br, bg, bb, bInt)
      end
      if auxInt > 0.01 then
        pushLight(auxX, auxY, auxRad, auxR, auxG, auxB, auxInt)
      end
      if bid == 3 and boss.throneOrbitScythes and boss.throneOrbitScythes.active then
        local orb = boss.throneOrbitScythes
        local oR = orb.radius or 135
        local oAng = orb.angle or 0
        local oBx, oBy = boss.x or 0, boss.y or 0
        for si = 0, 1 do
          local a = oAng + si * PI
          pushLight(oBx + cos(a) * oR, oBy + sin(a) * oR, 128, 0.96, 0.28, 0.34, 0.44)
        end
      end
    elseif boss.actionState ~= "SPAWN_INTRO" and not boss.isSubmerged and boss.actionState ~= "SUBTERRANEAN" and boss.actionState ~= "BURROW_CHASE" and boss.actionState ~= "BREACH_WINDUP" and boss.actionState ~= "CATACLYSM_BREACH_WINDUP" and boss.actionState ~= "CATACLYSM_BURROW_REPOSITION" and not boss.isExposed and boss.actionState ~= "STAGGERED_EXPOSED" and (boss.morphProgress or 0) <= 0.15 and boss.phase ~= 2 and not boss.isEnraged then
      pushLight(bLightX, bLightY, bRad * bp, br, bg, bb, bInt)
    end
    if bid == 2 then
      local pillars = boss.pillars
      if pillars then
        for i = 1, #pillars do
          local pil = pillars[i]
          if pil and pil.x and pil.y then
            if (pil.resonateTimer or 0) > 0 then
              pushLight(pil.x, pil.y, 86, 1.00, 0.50, 0.18, 0.58)
            else
              pushLight(pil.x, pil.y, 86, 1.00, 0.64, 0.28, 0.30)
            end
          end
        end
      end
      local orbitals = boss.orbitals
      if orbitals and #orbitals > 0 then
        local oLights = 0
        local isP3 = not not boss.isPhase3
        for oi = 1, #orbitals do
          if oLights >= 4 or count >= budget then break end
          local o = orbitals[oi]
          if o and o.active and not o.dead and (o.hp or 0) > 0 and o.x and o.y then
            local cg = o.chargeGlow or 0
            local boost = (cg > 0.15) and 1.35 or 1.0
            local oRad = (cg > 0.15) and 90 or 70
            if isP3 then
              pushLight(o.x, o.y, oRad, 1.0, 0.30, 0.20, 0.32 * boost)
            else
              pushLight(o.x, o.y, oRad, 1.0, 0.58, 0.20, 0.26 * boost)
            end
            oLights = oLights + 1
          end
        end
      end
      local vents = boss.thermalVents
      if vents and #vents > 0 then
        local vLights = 0
        for vi = 1, #vents do
          if vLights >= 3 or count >= budget then break end
          local v = vents[vi]
          if v and v.active and v.x and v.y and (v.life or 1) > 0 then
            local vFade = clamp01((v.life or 60) / 45)
            local vPulse = 0.92 + 0.08 * sin(fc * 0.12 + (v.pulsePhase or 0))
            pushLight(v.x, v.y, 104 * vPulse, 0.36, 0.96, 0.78, 0.38 * vFade)
            vLights = vLights + 1
          end
        end
      end
      if (boss.pillarBurstTimer or 0) > 0 and count < budget then
        local pbf = clamp01(boss.pillarBurstTimer / max(1, boss.pillarBurstMax or 18))
        pushLight(boss.pillarBurstX or boss.x, boss.pillarBurstY or boss.y, 260 * (0.72 + 0.28 * pbf), 1.0, 0.78, 0.34, 0.78 * pbf)
      end
      if boss.actionState == "CHANNELING_CATACLYSM" then
        local nBeams = boss.cataclysmBeams or 2
        local baseAng = boss.cataclysmAngle or 0
        local bLen = boss.cataclysmLen or 460
        for b = 0, nBeams - 1 do
          local ang = baseAng + b * (TAU / nBeams)
          local ca, sa = cos(ang), sin(ang)
          pushLight(boss.x + ca * (bLen * 0.30), boss.y + sa * (bLen * 0.30), 115, 1.0, 0.46, 0.16, 0.42)
          pushLight(boss.x + ca * (bLen * 0.65), boss.y + sa * (bLen * 0.65), 115, 1.0, 0.46, 0.16, 0.42)
          pushLight(boss.x + ca * (bLen * 0.95), boss.y + sa * (bLen * 0.95), 115, 1.0, 0.46, 0.16, 0.42)
        end
      end
    end
    if bid == 3 and boss.actionState ~= "DEATH_COLLAPSE" then
      local isVuln3 = boss.isVulnerable or boss.actionState == "RECOVERY"
      local isP3_3 = not not boss.isPhase3
      local isEnr3 = not not boss.isEnraged
      local lR, lG, lB, lRad, lInt
      if isVuln3 then
        lR, lG, lB, lRad, lInt = 0.40, 0.46, 0.52, 58, 0.14
      elseif isP3_3 then
        lR, lG, lB, lRad, lInt = 0.82, 0.18, 0.24, 80, 0.24
      elseif isEnr3 then
        lR, lG, lB, lRad, lInt = 0.72, 0.14, 0.20, 74, 0.20
      else
        lR, lG, lB, lRad, lInt = 0.20, 0.82, 0.88, 76, 0.24
      end
      local isIntro3 = (boss.actionState == "SPAWN_INTRO")
      local introP3 = isIntro3 and supremeReaperIntro.getIntroProgress(boss) or 1.0
      local lanterns = boss.lanterns
      if lanterns and #lanterns > 0 and (not isIntro3 or introP3 >= 0.70) then
        local lCount = 0
        for li = 1, #lanterns do
          if lCount >= 4 or count >= budget then break end
          local l = lanterns[li]
          if l and l.active and not l.dead and (l.hp or 1) > 0 then
            local realAng = l.angle or l.orbitAngle or 0
            local realDist = l.dist or 168
            local lx, ly, liRad, liInt
            if isIntro3 then
              local startP = 0.70 + (li - 1) * 0.03
              local uL = seg(introP3, startP, startP + 0.11)
              if uL > 0.01 then
                local ez = smoothstep(uL)
                local dist = lerp(42.0, realDist, ez)
                local ang = realAng - (1.0 - ez) * 1.10
                lx = boss.x + cos(ang) * dist
                ly = boss.y + 34 + sin(ang) * dist * 0.42
                liRad = lRad * lerp(0.55, 1.0, ez)
                liInt = lInt * ez
              end
            else
              lx = l.x or (boss.x + cos(realAng) * realDist)
              ly = l.y or (boss.y + 34 + sin(realAng) * realDist * 0.42)
              liRad = lRad
              liInt = lInt
            end
            if liInt and liInt > 0.005 then
              local pulseL = 0.94 + 0.06 * sin(fc * 0.11 + (l.flickerPhase or li))
              pushLight(lx, ly, liRad * pulseL, lR, lG, lB, liInt)
              lCount = lCount + 1
            end
          end
        end
      end
      local boom = boss.boomerangScythe
      if boom and boom.active and boom.x and boom.y and count < budget then
        pushLight(boom.x, boom.y, 115, lR, lG, lB, 0.28)
      end
    end
    if bid == 4 then
      pushLight(boss.x, boss.y, 175 * bp, 0.92, 0.32, 0.76, 0.36)
    elseif bid == 5 then
      local bSt = boss.actionState
      local m = clamp01(boss.morphProgress or ((boss.phase == 2) and 1.0 or 0.0))
      if bSt == "SPAWN_INTRO" then
        bLightX, bLightY, bRad, br, bg, bb, bInt, auxX, auxY, auxRad, auxR, auxG, auxB, auxInt = M.getBoss5IntroLightParams(boss)
        pushLight(bLightX, bLightY, bRad * bp, br, bg, bb, bInt)
        if auxInt > 0.01 then pushLight(auxX, auxY, auxRad, auxR, auxG, auxB, auxInt) end
      elseif bSt == "DEATH_COLLAPSE" then
        bLightX, bLightY, bRad, br, bg, bb, bInt = M.getBoss5DeathLightParams(boss)
        if bInt > 0.005 then
          pushLight(bLightX, bLightY, bRad * bp, br, bg, bb, bInt)
        end
      elseif boss.isSubmerged or bSt == "SUBTERRANEAN" or bSt == "BURROW_CHASE" or bSt == "BREACH_WINDUP" or bSt == "CATACLYSM_BREACH_WINDUP" or bSt == "CATACLYSM_BURROW_REPOSITION" then
        if m > 0.25 or boss.phase == 2 or boss.isEnraged then
          pushLight(boss.x, boss.y, 175 * bp, 0.24, 0.90, 0.38, 0.38)
        else
          pushLight(boss.x, boss.y, 150 * bp, 0.96, 0.68, 0.30, 0.24)
        end
      elseif boss.isExposed or bSt == "STAGGERED_EXPOSED" then
        pushLight(boss.x, boss.y, 260 * bp, 1.00, 0.86, 0.46, 0.56)
      elseif m > 0.15 or boss.phase == 2 or boss.isEnraged then
        local mt = clamp01(m > 0.15 and m or 1.0)
        local r2 = lerp(bl[1], 0.26, mt)
        local g2 = lerp(bl[2], 0.96, mt)
        local b2 = lerp(bl[3], 0.42, mt)
        local segs = boss.segments
        if segs and segs[1] then
          local emittedSpine = 0
          for ni = 1, #BOSS5_SPINE_LIGHT_NODES do
            if count >= budget then break end
            local node = BOSS5_SPINE_LIGHT_NODES[ni]
            local s = segs[node.idx]
            if s and not s.submerged and (s.z or 0) >= -12 and s.x and s.y then
              local sx = s.x
              local sy = s.y - (s.z or 0)
              if node.isHead then
                pushLight(sx, sy, lerp(bl[4], node.rad, mt) * bp, r2, g2, b2, lerp(bl[5], node.int, mt))
              else
                pushLight(sx, sy, node.rad * bp, node.r, node.g, node.b, node.int * mt)
              end
              emittedSpine = emittedSpine + 1
            end
          end
          if emittedSpine == 0 and count < budget then
            pushLight(boss.x, boss.y, 175 * bp, 0.24, 0.90, 0.38, 0.34 * mt)
          end
        elseif count < budget then
          pushLight(boss.x, boss.y, lerp(bl[4], 310, mt) * bp, r2, g2, b2, lerp(bl[5], 0.64, mt))
        end
      end
      if boss.quicksandMaw and boss.quicksandMaw.active then
        local qm = boss.quicksandMaw
        if qm.isPhase2 then
          pushLight(qm.x, qm.y, 220 * bp, 0.26, 0.96, 0.42, 0.36)
        else
          pushLight(qm.x, qm.y, 220 * bp, 0.98, 0.72, 0.30, 0.36)
        end
      end
      if boss.desertCataclysm and boss.desertCataclysm.active then
        local cat = boss.desertCataclysm
        local cr = cat.radius or 400
        local cAlpha = clamp01(cat.alpha or 1)
        local cPhase = cat.stormPhase or (fc * 0.045)
        for ci = 0, 1 do
          if count >= budget then break end
          local ca = cPhase * 1.15 + ci * PI
          local pulse = 0.20 + 0.10 * sin(fc * 0.14 + ci * 2.1)
          pushLight((cat.cx or 0) + cos(ca) * cr, (cat.cy or 0) + sin(ca) * cr, 230, 0.26, 0.96, 0.42, pulse * cAlpha)
        end
      end
      if (boss.cataclysmBoltTimer or 0) > 0 then
        local bf = clamp01(boss.cataclysmBoltTimer / max(1, boss.cataclysmBoltMax or 14))
        local bx = boss.cataclysmBoltX or boss.breachX or boss.x
        local by = boss.cataclysmBoltY or boss.breachY or boss.y
        if count < budget then
          pushLight(bx, by, 280 * (0.75 + 0.25 * bf), 0.26, 0.96, 0.42, 0.72 * bf)
        end
        if count < budget then
          pushLight(bx, by - 140, 190, 0.30, 0.96, 0.46, 0.42 * bf)
        end
      end
      -- Fase 30 / Phase 2: emerald/amber glow on active APOPHIS_EGGs scaled by hatch progress
      if boss.activeEggs and #boss.activeEggs > 0 then
        local eggs = boss.activeEggs
        for ei = 1, #eggs do
          if count >= budget - 2 then break end
          local egg = eggs[ei]
          if egg and not egg.dead then
            local ez = egg.z or 0
            local hMax = max(1, egg.hatchMaxTimer or 108)
            local hatchP = (egg.eggState == "FLYING") and 0 or clamp01(1 - (egg.hatchTimer or hMax) / hMax)
            local pulseRate = (hatchP >= 0.65) and 0.34 or 0.18
            local eggPulse = 0.85 + 0.15 * sin(fc * pulseRate + (egg.seed or ei))
            if egg.isPhase2 then
              pushLight(egg.x, egg.y - ez, (92 + 28 * hatchP) * eggPulse, 0.26, 0.96, 0.42, (0.32 + 0.26 * hatchP) * eggPulse)
            else
              pushLight(egg.x, egg.y - ez, (70 + 26 * hatchP) * eggPulse, 0.98, 0.72, 0.32, (0.20 + 0.22 * hatchP) * eggPulse)
            end
          end
        end
      end
      if (boss.outcropBurstTimer or 0) > 0 and count < budget then
        local obf = clamp01(boss.outcropBurstTimer / max(1, boss.outcropBurstMax or 18))
        pushLight(boss.outcropBurstX or boss.x, boss.outcropBurstY or boss.y, 220 * (0.72 + 0.28 * obf), 1.0, 0.82, 0.38, 0.68 * obf)
      end
    end
  end

  if world.enemies then
    local slagLights = 0
    local enemies = world.enemies
    for i = 1, #enemies do
      if slagLights >= 4 or count >= budget - 4 then break end
      local m = enemies[i]
      if m and not m.dead and m.baseType == "MAGMA_SLAG" and (m.hp or 0) > 0 then
        local ign = (m.slagState == "IGNITE")
        pushLight(m.x, m.y, ign and 104 or 74, 1.0, 0.46, 0.14, ign and 0.56 or 0.34)
        slagLights = slagLights + 1
      end
    end
  end

  local theme = world.arenaTheme or environment.getTheme()
  if theme == "ABYSS" then
    local cx = (boss and boss.arenaCenterX) or 0
    local cy = (boss and boss.arenaCenterY) or 0
    local corePulse = 1.0 + sin(fc * 0.05) * 0.06
    pushLight(cx, cy, 420 * corePulse, 0.36, 0.72, 1.0, 0.34)
    pushLight(cx, cy, 195 * corePulse, 0.78, 0.34, 0.98, 0.28)
  elseif theme == "ASHLANDS" and cam then
    local structs, sCount = arenaObstacles.getVisibleStructures("ASHLANDS", cam)
    local brazierLights = 0
    for i = 1, sCount do
      if brazierLights >= 6 or count >= budget - 2 then break end
      local s = structs[i]
      if s and s.kind == "ash_brazier" then
        local fp = 0.94 + sin(fc * 0.11 + (s.seed or 0) * 12) * 0.06
        pushLight(s.x, s.y - 26, 105 * fp, 1.0, 0.44, 0.14, 0.32)
        brazierLights = brazierLights + 1
      end
    end
  end

  -- 3. Blood Altar (when active outside boss arenas)
  local altar = world.activeBloodAltar
  if altar and not world.bossMode and not boss then
    local fadeA = (altar.fadeAlpha ~= nil) and altar.fadeAlpha or 1.0
    if fadeA > 0.02 then
      local isAct = (altar.state == "ACTIVE")
      local isWarn = isAct and not not altar.isWarning
      local hb = sin(fc * (isAct and 0.22 or 0.08)) * 0.08
      local rad = (altar.ritualRadius or 190) * (isAct and 1.48 or 1.15)
      pushLight(altar.x, altar.y, rad, 1.0, isWarn and 0.14 or 0.20, isWarn and 0.24 or 0.22, ((isAct and 0.76 or 0.44) + hb) * fadeA)
      pushLight(altar.x, altar.y - 12, isAct and 115 or 80, 1.0, 0.72, 0.34, (isAct and 0.48 or 0.28) * fadeA)
    end
  end

  -- 3.5. Transient Combat Impact Light Flashes (up to 6 active slots, quadratic falloff)
  local df = lastFlashFrame and max(0, min(3, fc - lastFlashFrame)) or 0
  lastFlashFrame = fc
  local frozen = not not (world.isPaused or world.isLevelUpOpen or world.chestModal)
  local emittedFlashes = 0
  for i = 1, MAX_IMPACT_FLASHES do
    local f = impactFlashes[i]
    if f.active then
      if not frozen and df > 0 then
        f.life = f.life - df
      end
      if f.life <= 0 then
        f.active = false
      elseif emittedFlashes < 6 then
        local t = max(0, min(1, f.life / max(1, f.maxLife)))
        local effInt = f.intensity * t * t
        local effRad = f.radius * (0.78 + 0.32 * (1 - t))
        pushLight(f.x, f.y, effRad, f.r, f.g, f.b, effInt)
        emittedFlashes = emittedFlashes + 1
      end
    end
  end

  -- 4. Ground Hazards (Fire, Alchemist, Acid, Frost, Shockwaves) & Player Projectiles
  local puddles = world.acidPuddles
  if puddles then
    local nP = #puddles
    for i = 1, nP do
      if count >= budget - 8 then break end
      local p = puddles[i]
      if p and p.x and p.y then
        local maxL = p.maxLife or 220
        local fade = min(1, max(0, (p.life or 0) / (maxL * 0.45)))
        if fade > 0.05 then
          local rad = max(56, (p.radius or 32) * (p.isFire and 2.85 or 2.25))
          if p.isFire or p.isIgnisStep then
            local flick = 0.88 + sin(fc * 0.35 + i * 2.1) * 0.12
            pushLight(p.x, p.y, rad, 1.0, 0.56, 0.16, 0.54 * fade * flick)
          elseif p.isApophisBile then
            pushLight(p.x, p.y, rad * 0.95, 0.26, 0.96, 0.42, 0.38 * fade)
          elseif p.isAlchemist then
            local cr, cg, cb = p.isEvolved and 0.78 or 0.66, p.isEvolved and 0.48 or 0.30, 1.0
            pushLight(p.x, p.y, rad, cr, cg, cb, 0.36 * fade)
          elseif p.isEnemy and not p.isCaustic then
            local cr, cg, cb = parseHex(p.color, 1.0, 0.26, 0.30)
            pushLight(p.x, p.y, rad * 0.9, cr, cg, cb, 0.34 * fade)
          else
            pushLight(p.x, p.y, rad * 0.95, 0.26, 0.95, 0.46, 0.36 * fade)
          end
        end
      end
    end
  end

  -- Residual warm ember lighting along cooling Ignis scorch trails (zero-GC)
  local maxScorch = ignisUlt.getMaxScorchTrails()
  for si = 1, maxScorch do
    if count >= budget - 8 then break end
    for li = 1, #SCORCH_LIGHT_FRACS do
      if count >= budget - 8 then break end
      local ok, lx, ly, lRad, lr, lg, lb, lInt = ignisUlt.sampleScorchLight(si, SCORCH_LIGHT_FRACS[li], fc)
      if ok and lInt > 0.015 then
        pushLight(lx, ly, lRad, lr, lg, lb, lInt)
      end
    end
  end

  local pAreas = world.persistentAreas
  if pAreas then
    for i = 1, #pAreas do
      if count >= budget - 6 then break end
      local a = pAreas[i]
      if a and a.x and a.y then
        local ar = max(72, (a.radius or 48) * 2.0)
        if a.type == "FROST" then
          pushLight(a.x, a.y, ar, 0.38, 0.84, 1.0, 0.42)
        else
          local cr, cg, cb = parseHex(a.color, 0.62, 0.42, 1.0)
          pushLight(a.x, a.y, ar, cr, cg, cb, 0.32)
        end
      end
    end
  end

  local shockwaves = world.bossShockwaves
  if shockwaves then
    for i = 1, #shockwaves do
      if count >= budget - 6 then break end
      local sw = shockwaves[i]
      if sw and sw.x and sw.y then
        local fade = max(0, 1 - (sw.radius or 16) / max(1, sw.maxRadius or 240))
        if fade > 0.08 then
          local cr, cg, cb = parseColorRgb(sw.colorRgb)
          if not cr then cr, cg, cb = parseHex(sw.color, 1.0, 0.54, 0.18) end
          pushLight(sw.x, sw.y, max(85, (sw.radius or 32) * 1.45), cr, cg, cb, 0.46 * fade)
        end
      end
    end
  end

  local bullets = world.bullets
  if bullets then
    local usedBullets = 0
    for i = 1, #bullets do
      if usedBullets >= 8 or count >= budget - 4 then break end
      local b = bullets[i]
      if b and b.x and b.y then
        local bt = b.type
        if bt == "STAFF" then
          local evo = b.isEvolved or b.evolved
          pushLight(b.x, b.y, evo and 82 or 66, evo and 1.0 or 0.46, evo and 0.78 or 0.88, evo and 0.32 or 1.0, 0.38)
          usedBullets = usedBullets + 1
        elseif bt == "HAMMER_SLAM" then
          pushLight(b.x, b.y, 128, 1.0, 0.84, 0.42, 0.54)
          usedBullets = usedBullets + 1
        elseif bt == "SWORD" and (b.isEvolved or b.evolved) then
          pushLight(b.x, b.y, 76, 0.52, 0.92, 1.0, 0.34)
          usedBullets = usedBullets + 1
        elseif bt == "POTION" then
          pushLight(b.x, b.y, 68, 0.68, 0.42, 1.0, 0.32)
          usedBullets = usedBullets + 1
        end
      end
    end
  end

  -- 5. Dropped Chests, Enemy/Boss Projectiles & Rare Gems (remaining budget)
  local chests = world.chests
  if chests then
    for i = 1, #chests do
      if count >= budget then break end
      local ch = chests[i]
      if ch and ch.x and ch.y then
        local tier = ch.tier or (ch.isGoldChest and "BOSS" or "MINI_BOSS")
        local pulse = 1.0 + sin(fc * 0.08 + (ch.pulseOffset or 0)) * 0.12
        if tier == "LEGENDARY_ALTAR" then
          pushLight(ch.x, ch.y + (ch.z or 0), 118 * pulse, 1.0, 0.28, 0.34, 0.52)
        elseif tier == "MINI_BOSS" then
          pushLight(ch.x, ch.y + (ch.z or 0), 96 * pulse, 0.30, 0.76, 1.0, 0.40)
        else
          pushLight(ch.x, ch.y + (ch.z or 0), 112 * pulse, 1.0, 0.82, 0.26, 0.48)
        end
      end
    end
  end

  local bProj = world.bossProjectiles
  if bProj then
    for i = 1, #bProj do
      if count >= budget then break end
      local bp = bProj[i]
      if bp and bp.x and bp.y then
        if bp.type == "SOUL_SCYTHE" then
          local ret = bp.isReturning == true
          pushLight(bp.x, bp.y, 92, ret and 1.0 or 0.18, ret and 0.32 or 0.88, ret and 0.38 or 0.90, 0.42)
        elseif bp.type == "BILE_LOB" then
          pushLight(bp.x, bp.y - (bp.arcZ or 0), 86, 0.26, 0.96, 0.42, 0.38)
        elseif bp.type == "BILE_SHARD" then
          pushLight(bp.x, bp.y, 72, 0.26, 0.96, 0.42, 0.34)
        elseif bp.type == "SANDSTONE_SHARD" then
          pushLight(bp.x, bp.y, 62, 0.92, 0.72, 0.38, 0.22)
        elseif bp.type == "MONOLITH_ORB" then
          pushLight(bp.x, bp.y, 102, 1.0, 0.56, 0.18, 0.48)
        else
          pushLight(bp.x, bp.y, 96, 1.0, 0.50, 0.14, 0.45)
        end
      end
    end
  end

  local eBullets = world.enemyBullets
  if eBullets then
    for i = 1, #eBullets do
      if count >= budget then break end
      local eb = eBullets[i]
      local fadeA = eb and eb.fadeAlpha or nil
      if eb and eb.x and eb.y and (fadeA == nil or fadeA > 0.02) then
        local bKind = eb.bulletType or eb.kind
        local cr, cg, cb
        local lRad = max(54, (eb.radius or 6) * 8.5)
        local lInt = 0.30
        if bKind == "TECH" then
          cr, cg, cb = parseHex(eb.color, 1.0, 0.35, 0.27)
          lRad = max(64, (eb.radius or 6) * 10.0)
          lInt = 0.38
        elseif bKind == "ACID_SPIT" then
          cr, cg, cb = 0.18, 0.90, 0.45
        elseif bKind == "BELL_WAVE" then
          cr, cg, cb = 1.0, 0.84, 0.30
        elseif bKind == "MIRROR_SHARD" then
          cr, cg, cb = 0.55, 0.91, 1.0
        elseif bKind == "RUNE_BOLT" then
          cr, cg, cb = parseHex(eb.color, 0.44, 0.63, 1.0)
        elseif bKind == "FIRE_SHRAPNEL" then
          cr, cg, cb = 1.0, 0.54, 0.16
        elseif bKind == "CHAOS" then
          cr, cg, cb = 0.95, 0.24, 0.42
          lInt = 0.36
        elseif bKind == "MAGMA_ORB" then
          cr, cg, cb = 1.0, 0.50, 0.14
          lRad = max(64, (eb.radius or 6.5) * 10.0)
          lInt = 0.40
        elseif bKind == "COSMIC_BOLT" then
          cr, cg, cb = 0.92, 0.30, 0.72
          lRad = max(62, (eb.radius or 6) * 9.5)
          lInt = 0.38
        elseif bKind == "QUANTUM_SHARD" then
          cr, cg, cb = 0.48, 0.94, 1.0
          lInt = 0.34
        elseif bKind == "PHALANX_JAVELIN" then
          cr, cg, cb = parseHex(eb.color, 0.46, 0.72, 1.0)
          lInt = 0.30
        else
          cr, cg, cb = parseHex(eb.color, 1.0, 0.36, 0.48)
        end
        if fadeA ~= nil then
          lInt = lInt * fadeA
          lRad = lRad * (0.65 + 0.35 * fadeA)
        end
        pushLight(eb.x, eb.y, lRad, cr, cg, cb, lInt)
      end
    end
  end

  local gems = world.gems
  if gems then
    for i = 1, #gems do
      if count >= budget then break end
      local g = gems[i]
      if g and g.x and g.y then
        if g.isSuper then
          pushLight(g.x, g.y + (g.z or 0), 82, 0.88, 0.38, 1.0, 0.38)
        elseif g.tier == 3 then
          pushLight(g.x, g.y + (g.z or 0), 58, 1.0, 0.84, 0.28, 0.26)
        end
      end
    end
  end

  lastLightCount = count
end

function M.render(world, player, cam, frameCount, postfx)
  if not ready or not world or not cam or not postfx or not postfx.isCapturingWorld or not postfx.isCapturingWorld() then
    return
  end
  local curScene = postfx.getSceneCanvas()
  if not curScene then return end

  local lg = love.graphics
  local fc = frameCount or 0
  local lw, lh = ensureLightCanvas(cam.viewW, cam.viewH)
  local pw, ph = postfx.getCapturePixelDimensions()
  local targetLit = ensureLitCanvas(pw, ph, curScene)

  collectLights(world, player, cam, fc)

  -- Pass 1: Render additive lightmap at half resolution (1 single SpriteBatch draw call)
  lg.push("all")
  lg.setShader()
  lg.setCanvas(lightCanvas)
  lg.clear(0, 0, 0, 1)
  lg.origin()
  lg.scale(lw / max(1, cam.viewW), lh / max(1, cam.viewH))
  lg.scale(cam.zoom, cam.zoom)
  local rx, ry = cam.getLatchedRenderOffset()
  lg.translate(rx, ry)
  lg.setBlendMode("add", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  if lastLightCount > 0 then
    lg.draw(lightBatch)
  end
  lg.pop()

  -- Pass 2: Composite ambient sky + additive lightmap over sceneCanvas -> targetLit (zero-copy swap)
  local ar, ag, ab, sr, sg, sb, dx, dy, skyGrad, litBoost, contrast, sat = M.getActiveLightingParams(world)
  ambVec[1], ambVec[2], ambVec[3] = ar, ag, ab
  skyTintVec[1], skyTintVec[2], skyTintVec[3] = sr, sg, sb
  skyDirVec[1], skyDirVec[2] = dx, dy

  lg.push("all")
  lg.setCanvas({ targetLit, stencil = true })
  lg.clear(0, 0, 0, 1)
  lg.origin()
  lg.setBlendMode("replace", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  lg.setShader(compShader)
  compShader:send("u_lightMap", lightCanvas)
  compShader:send("u_ambientColor", ambVec)
  compShader:send("u_skyTint", skyTintVec)
  compShader:send("u_skyDir", skyDirVec)
  compShader:send("u_skyGrad", skyGrad)
  compShader:send("u_litBoost", litBoost)
  compShader:send("u_contrast", contrast)
  compShader:send("u_saturation", sat)
  lg.draw(curScene, 0, 0)
  lg.setShader()
  lg.pop()

  local prevScene = postfx.swapSceneCanvas(targetLit)
  if prevScene then
    litCanvas = prevScene
  end
end

-- Self-contained unit smoke test (avoids adding LuaJIT upvalues to main.lua)
function M.runUnitTest(worldPipeline, graphicsQuality, postfx)
  local lg = love.graphics
  local worldMod = require("src.state.world")
  local playerMod = require("src.entities.player")
  local spawner = require("src.entities.spawner")
  local combat = require("src.systems.combat")
  local vg = require("src.render.vg")
  local prevC = lg.getCanvas()
  local testC = nil
  local ok, err = pcall(function()
    assert(ready == true, "lightingSystem must be initialized and ready")
    local expected = { "CEMETERY", "VAMPIRE", "DESERT", "SANDWORM", "ASHLANDS", "MONOLITH", "HIGHLANDS", "REAPER", "SANCTUARY", "ABYSS" }
    for _, t in ipairs(expected) do
      local prof = BIOME_PROFILES[t]
      assert(prof and prof.ambient and prof.skyTint and prof.skyDir and prof.litBoost, "Missing lighting profile for biome " .. t)
    end

    testC = lg.newCanvas(640, 360, { msaa = 0, dpiscale = 1 })
    local qCam = {
      x = -320, y = -180, viewW = 640, viewH = 360, camViewW = 640, camViewH = 360, zoom = 1.0, baseZoom = 1.0,
      getLatchedRenderOffset = function() return 320, 180 end,
    }
    graphicsQuality.setVisualQuality("high")

    -- Case 1: CEMETERY + Blood Altar + Fire puddle + Chest
    local w1 = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    playerMod.reset("KNIGHT")
    playerMod.player.auraLvl = 2
    playerMod.player.orbitals = 2
    w1.activeBloodAltar = { x = 120, y = -20, state = "ACTIVE", ritualRadius = 190, fadeAlpha = 1.0 }
    w1.acidPuddles = { { x = -60, y = 40, radius = 38, isFire = true, life = 180, maxLife = 220 } }
    w1.chests = { { x = -110, y = -40, z = 0, tier = "BOSS", isGoldChest = true, pulseOffset = 0 } }
    environment.setThemeImmediate("CEMETERY")

    lg.setCanvas({ testC, stencil = true })
    lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for CEMETERY")
    local beforeSwap = postfx.getSceneCanvas()
    assert(worldPipeline.runLightingPass(w1, playerMod.player, qCam, 30) == true, "CEMETERY lighting pass must execute")
    assert(lightCanvas ~= nil and lastLightCount >= 5, "Expected lightCanvas and >=5 lights in CEMETERY, got " .. tostring(lastLightCount))
    assert(postfx.getSceneCanvas() ~= beforeSwap, "lighting pass must swap sceneCanvas")
    assert(lg.getCanvas() == postfx.getSceneCanvas(), "worldPipeline must restore swapped sceneCanvas for Stage C")
    assert(lg.getShader() == nil, "Shader leak after CEMETERY lighting pass")
    local bm1 = lg.getBlendMode()
    assert(bm1 == "alpha", "Blend leak after CEMETERY lighting pass: " .. tostring(bm1))
    postfx.endWorldCaptureAndDraw(640, 360, nil)
    assert(lg.getShader() == nil, "Shader leak after endWorldCaptureAndDraw")

    -- Case 2: ABYSS + Boss 4 (ping-pong swap back)
    local w2 = worldMod.new({ arenaTheme = "ABYSS", sandboxMode = true })
    local b4 = spawner.spawnBoss(w2, playerMod.player, 4, nil, qCam, combat)
    b4.arenaCenterX, b4.arenaCenterY = 0, 0
    environment.setThemeImmediate("ABYSS")

    lg.setCanvas({ testC, stencil = true })
    lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for ABYSS")
    assert(worldPipeline.runLightingPass(w2, playerMod.player, qCam, 60) == true, "ABYSS lighting pass must execute")
    assert(lastLightCount >= 3, "Expected >=3 lights in ABYSS boss fight, got " .. tostring(lastLightCount))
    postfx.endWorldCaptureAndDraw(640, 360, "pause")
    assert(lg.getShader() == nil and math.abs(vg.getAlpha() - 1) < 1e-4, "State leak after ABYSS stasis blur")

    -- Case 3: SANDWORM + Boss 5 (Apófis) SPAWN_INTRO convergence, Phase 2 dynamic dusk, multi-node spine & Submerged
    local _, _, radE, rE, gE, bE, intE, _, _, _, _, _, _, auxIE = M.getBoss5IntroLightParams({ bossId = 5, x = 0, y = 0, introTimer = 0, introDuration = 360 })
    local bl5 = BOSS_LIGHTS[5]
    assert(math.abs(radE - bl5[4]) < 1e-3 and math.abs(rE - bl5[1]) < 1e-3 and math.abs(gE - bl5[2]) < 1e-3 and math.abs(bE - bl5[3]) < 1e-3 and math.abs(intE - bl5[5]) < 1e-3 and auxIE == 0, "Boss 5 intro light must converge to BOSS_LIGHTS[5]")
    local w5 = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
    environment.setThemeImmediate("SANDWORM")
    local arN, agN, abN = M.getActiveLightingParams(nil)
    assert(math.abs(arN - 0.72) < 1e-3 and math.abs(agN - 0.58) < 1e-3 and math.abs(abN - 0.46) < 1e-3, "SANDWORM nil world must return F1 base ambient")
    w5.currentBoss = { bossId = 5, x = 40, y = 0, hp = 46500, maxHp = 46500, phase = 1, morphProgress = 0.0, actionState = "CHASE" }
    local ar0, ag0, ab0, _, _, _, _, _, _, lb0, ct0 = M.getActiveLightingParams(w5)
    assert(math.abs(ar0 - 0.72) < 1e-3 and math.abs(ag0 - 0.58) < 1e-3 and math.abs(ab0 - 0.46) < 1e-3 and math.abs(lb0 - 1.28) < 1e-3 and math.abs(ct0 - 1.06) < 1e-3, "SANDWORM F1 lighting params mismatch")
    w5.currentBoss.morphProgress = 0.5
    local arM, _, _, _, _, _, _, _, _, lbM, ctM = M.getActiveLightingParams(w5)
    assert(arM < 0.72 and arM > 0.48 and lbM > 1.28 and lbM < 1.36 and ctM > 1.06 and ctM < 1.11, "SANDWORM mid-morph lighting must interpolate strictly")
    w5.currentBoss.phase = 2; w5.currentBoss.morphProgress = 1.0
    local ar1, ag1, ab1, sr1, sg1, sb1, _, _, _, lb1, ct1 = M.getActiveLightingParams(w5)
    assert(math.abs(ar1 - 0.48) < 1e-3 and math.abs(ag1 - 0.42) < 1e-3 and math.abs(ab1 - 0.36) < 1e-3, "SANDWORM F2 ambient mismatch")
    assert(math.abs(sr1 - 0.76) < 1e-3 and math.abs(sg1 - 0.88) < 1e-3 and math.abs(sb1 - 0.62) < 1e-3, "SANDWORM F2 skyTint mismatch")
    assert(math.abs(lb1 - 1.36) < 1e-3 and math.abs(ct1 - 1.11) < 1e-3, "SANDWORM F2 litBoost/contrast mismatch")
    w5.currentBoss.actionState = "DEATH_COLLAPSE"; w5.currentBoss.deathProgress = 0.59
    assert(math.abs(M.getBoss5PhaseMorph(w5) - 1.0) < 1e-3, "DEATH_COLLAPSE at 0.59 must preserve full dusk")
    w5.currentBoss.deathProgress = 0.85
    assert(math.abs(M.getBoss5PhaseMorph(w5) - 0.0) < 1e-3, "DEATH_COLLAPSE at 0.85 must fade dusk back to 0")
    w5.currentBoss.deathProgress = 1.0
    assert(math.abs(M.getBoss5PhaseMorph(w5) - 0.0) < 1e-3, "DEATH_COLLAPSE at 1.0 must fade dusk back to 0")
    -- Boss 5 4-act death light params & pass verification
    local _, _, dRad1, _, _, _, dInt1 = M.getBoss5DeathLightParams({ bossId = 5, x = 0, y = 0, deathProgress = 0.15, phase = 1 })
    local _, _, _, dR3, dG3, _, dInt3 = M.getBoss5DeathLightParams({ bossId = 5, x = 0, y = 0, deathProgress = 0.68, phase = 2, deathStorm = { lightningFrac = 0.8 } })
    local _, _, _, _, _, _, dInt4 = M.getBoss5DeathLightParams({ bossId = 5, x = 0, y = 0, deathProgress = 0.92, phase = 2 })
    assert(dRad1 > 280 and dInt1 > 0.6 and dR3 > dG3 and dInt3 > dInt4 and dInt4 > 0.1, "Boss 5 death light 4-act curve invalid")
    w5.currentBoss.hp = 0; w5.currentBoss.deathProgress = 0.62; w5.currentBoss.deathStorm = { active = true, lightningFrac = 0.5 }
    lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for Boss 5 DEATH_COLLAPSE")
    assert(worldPipeline.runLightingPass(w5, playerMod.player, qCam, 96) == true, "Boss 5 DEATH_COLLAPSE lighting pass must execute")
    w5.currentBoss.hp = 46500; w5.currentBoss.deathStorm = nil
    w5.currentBoss.actionState = "CHASE"; w5.currentBoss.deathProgress = 0

    -- Multi-node spine light verification (segs[1], segs[6], segs[12])
    local prevOrb, prevAura = playerMod.player.orbitals, playerMod.player.auraLvl
    playerMod.player.orbitals = 0; playerMod.player.auraLvl = 0
    local segs = {}
    for si = 1, 16 do
      segs[si] = { x = 40 - (si - 1) * 14, y = 0, z = 12, submerged = false }
    end
    w5.currentBoss.segments = segs
    lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for SANDWORM 3-node")
    assert(worldPipeline.runLightingPass(w5, playerMod.player, qCam, 90) == true, "SANDWORM Boss 5 P2 3-node lighting pass must execute")
    assert(lastLightCount == 4, "Expected 4 lights (1 hero + 3 spine nodes), got " .. tostring(lastLightCount))
    postfx.endWorldCaptureAndDraw(640, 360, nil)
    segs[12].submerged = true
    lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for SANDWORM 2-node")
    assert(worldPipeline.runLightingPass(w5, playerMod.player, qCam, 92) == true, "SANDWORM Boss 5 P2 2-node lighting pass must execute")
    assert(lastLightCount == 3, "Expected 3 lights with segs[12] submerged, got " .. tostring(lastLightCount))
    postfx.endWorldCaptureAndDraw(640, 360, nil)
    segs[6].submerged = true
    lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for SANDWORM 1-node")
    assert(worldPipeline.runLightingPass(w5, playerMod.player, qCam, 93) == true, "SANDWORM Boss 5 P2 1-node lighting pass must execute")
    assert(lastLightCount == 2, "Expected 2 lights with segs[6] and segs[12] submerged, got " .. tostring(lastLightCount))
    postfx.endWorldCaptureAndDraw(640, 360, nil)
    playerMod.player.orbitals, playerMod.player.auraLvl = prevOrb, prevAura
    w5.currentBoss.segments = nil

    -- Fase 20: Cataclysm breach bolt adds +2 transient emerald lights
    playerMod.player.orbitals = 0; playerMod.player.auraLvl = 0
    w5.currentBoss.cataclysmBoltTimer = 0
    lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for SANDWORM bolt baseline")
    assert(worldPipeline.runLightingPass(w5, playerMod.player, qCam, 94) == true, "Bolt baseline lighting pass must execute")
    local baseBoltLights = lastLightCount
    postfx.endWorldCaptureAndDraw(640, 360, nil)
    w5.currentBoss.cataclysmBoltTimer = 14; w5.currentBoss.cataclysmBoltMax = 14
    w5.currentBoss.cataclysmBoltX = 40; w5.currentBoss.cataclysmBoltY = 0
    lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for SANDWORM bolt active")
    assert(worldPipeline.runLightingPass(w5, playerMod.player, qCam, 94) == true, "Bolt active lighting pass must execute")
    assert(lastLightCount == baseBoltLights + 2,
      string.format("Expected +%d bolt lights, got %d vs base %d", 2, lastLightCount, baseBoltLights))
    postfx.endWorldCaptureAndDraw(640, 360, nil)
    w5.currentBoss.cataclysmBoltTimer = 0
    playerMod.player.orbitals, playerMod.player.auraLvl = prevOrb, prevAura

    -- Fase 30: F2 egg emerald glow (+1) & outcrop shatter burst (+1)
    playerMod.player.orbitals = 0; playerMod.player.auraLvl = 0
    w5.currentBoss.activeEggs = nil; w5.currentBoss.outcropBurstTimer = 0
    lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true)
    assert(worldPipeline.runLightingPass(w5, playerMod.player, qCam, 94) == true)
    local baseEggLights = lastLightCount
    postfx.endWorldCaptureAndDraw(640, 360, nil)
    w5.currentBoss.activeEggs = { { x = 60, y = 20, z = 0, isPhase2 = true, dead = false } }
    w5.currentBoss.outcropBurstTimer = 18; w5.currentBoss.outcropBurstMax = 18
    w5.currentBoss.outcropBurstX = -50; w5.currentBoss.outcropBurstY = 10
    lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true)
    assert(worldPipeline.runLightingPass(w5, playerMod.player, qCam, 94) == true)
    assert(lastLightCount == baseEggLights + 2,
      string.format("Expected +2 Fase 30 lights (egg+outcrop), got %d vs base %d", lastLightCount, baseEggLights))
    postfx.endWorldCaptureAndDraw(640, 360, nil)
    w5.currentBoss.activeEggs = nil; w5.currentBoss.outcropBurstTimer = 0
    playerMod.player.orbitals, playerMod.player.auraLvl = prevOrb, prevAura

    -- Boss 1 MIST_DASH dynamic light envelopes + full VAMPIRE lighting pass
    do
      local lxw, _, radw, _, _, _, intw, axw, _, _, _, _, _, aiw = M.getBoss1MistLightParams({
        bossId = 1, x = 0, y = 0, actionState = "WINDUP", currentSkill = "MIST_DASH", aimAngle = 0, mistWindupProgress = 0.72
      })
      assert(lxw > 0 and axw > lxw and aiw > 0.15 and intw > 0.70, "Boss 1 MIST_DASH WINDUP light mismatch")
      local lxd, _, _, _, _, _, _, axd, _, _, _, _, _, aid = M.getBoss1MistLightParams({
        bossId = 1, x = 0, y = 0, actionState = "MIST_DASH", mistState = "DASHING", mistAngle = 0
      })
      assert(lxd > 0 and axd < 0 and aid > 0.2, "Boss 1 MIST_DASH lance/wake light mismatch")
      local _, _, radp, _, _, _, intp, _, _, _, _, _, _, aip = M.getBoss1MistLightParams({
        bossId = 1, x = 0, y = 0, actionState = "MIST_DASH_PAUSE", mistState = "PIVOT", aimAngle = 2.45, mistPauseProgress = 0.5
      })
      assert(radp > 270 and intp > 0.75 and aip > 0.1, "Boss 1 MIST_DASH_PAUSE pivot light mismatch")
      local _, _, radb, _, _, _, intb = M.getBoss1MistLightParams({
        bossId = 1, x = 0, y = 0, actionState = "MIST_BRAKE", mistBrakeProgress = 0.92
      })
      assert(radb > 315 and intb > 0.88, "Boss 1 MIST_BRAKE burst light mismatch")

      local w1m = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
      w1m.currentBoss = { bossId = 1, x = 20, y = 0, hp = 30000, maxHp = 30000, actionState = "MIST_DASH", mistState = "DASHING", mistAngle = 0 }
      environment.setThemeImmediate("VAMPIRE")
      lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
      assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for VAMPIRE MIST_DASH")
      assert(worldPipeline.runLightingPass(w1m, playerMod.player, qCam, 96) == true, "VAMPIRE MIST_DASH lighting pass must execute")
      assert(lastLightCount >= 3, "Expected >=3 lights in VAMPIRE MIST_DASH, got " .. tostring(lastLightCount))
      assert(lg.getShader() == nil and (lg.getBlendMode()) == "alpha", "State leak after VAMPIRE MIST_DASH lighting pass")
      postfx.endWorldCaptureAndDraw(640, 360, nil)
    end

    -- REAPER P1/P2/P3 dynamic atmosphere verification
    do
      environment.setThemeImmediate("REAPER")
      local wr = { currentBoss = { bossId = 3, x = 0, y = 0, hp = 165000, maxHp = 165000, isEnraged = false, isPhase3 = false, actionState = "IDLE" } }
      local r1a, r1b, r1c = M.getActiveLightingParams(wr)
      assert(math.abs(r1a - 0.49) < 1e-3 and math.abs(r1b - 0.61) < 1e-3 and math.abs(r1c - 0.67) < 1e-3, "REAPER P1 ambient mismatch")
      wr.currentBoss.isEnraged = true
      local r2a, r2b, r2c, _, _, _, _, _, _, lb2 = M.getActiveLightingParams(wr)
      assert(math.abs(r2a - 0.38) < 1e-3 and math.abs(r2b - 0.42) < 1e-3 and math.abs(r2c - 0.48) < 1e-3 and lb2 > 1.40, "REAPER P2 ambient mismatch")
      wr.currentBoss.isPhase3 = true
      local r3a, r3b, r3c, r3sr, _, r3sb, _, _, _, lb3 = M.getActiveLightingParams(wr)
      assert(math.abs(r3a - 0.34) < 1e-3 and math.abs(r3b - 0.33) < 1e-3 and math.abs(r3c - 0.39) < 1e-3 and r3sr > r3sb and lb3 > 1.45, "REAPER P3 ambient/skyTint mismatch")
      environment.setThemeImmediate("SANDWORM")
    end

    w5.currentBoss.actionState = "SUBTERRANEAN"; w5.currentBoss.isSubmerged = true
    lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for SANDWORM submerged")
    assert(worldPipeline.runLightingPass(w5, playerMod.player, qCam, 95) == true, "SANDWORM Boss 5 submerged lighting pass must execute")
    postfx.endWorldCaptureAndDraw(640, 360, nil)
    assert(lg.getShader() == nil, "Shader leak after SANDWORM lighting pass")
  end)
  lg.setShader()
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  vg.reset()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  if testC then testC:release() end
  postfx.onLowMemory()
  M.onLowMemory()
  M.clearFlashes()
  graphicsQuality.setVisualQuality("medium")
  environment.setThemeImmediate("CEMETERY")
  if not ok then print("[UNIT PHASE5 LIGHTING ERR]", tostring(err)) end
  return ok
end

return M
