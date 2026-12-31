-- GPU-accelerated multi-material fluid puddle pool & physical 10-second lifecycle renderer.
-- Bakes a 16-variant (4x4 = 512x512) RGBA8 fluid atlas once via GLSL -> ImageData -> Image (survives Android context loss).
-- Classifies all 47 creatures (25 horde, VAMPIRE_GARGOYLE per-skin, 16 minibosses, 5 bosses) into 7 blood/fluid groups,
-- all auto-batched into 1 single GPU draw call.
local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")

local math_min = math.min
local math_max = math.max
local math_random = math.random
local math_floor = math.floor
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

local MAX_BLOOD_SPLATS = 110
local MAX_BLOOD_LIFE = 10.0
local FADE_START = 7.0
local DRY_START = 0.25
local DRY_DURATION = 5.25
local GROW_DURATION = 0.28
local GROUND_Y_SQUASH = 0.78

local ATLAS_COLS = 4
local ATLAS_ROWS = 4
local TILE_SIZE = 128
local ATLAS_W = ATLAS_COLS * TILE_SIZE -- 512
local ATLAS_H = ATLAS_ROWS * TILE_SIZE -- 512
local VARIANT_COUNT = ATLAS_COLS * ATLAS_ROWS -- 16

local TYPES = {
  CRIMSON = 0, -- Living / Vampiric arterial-venous blood
  PUTRID  = 1, -- Necrotic olive-ochre rotting bile / sludge
  INSECT  = 2, -- Venom-emerald (0.05..0.42) & Parasite cyan-teal (0.58..0.95) hemolymph
  OIL     = 3, -- Viscous black hydraulic oil / wet concrete sludge
  MAGMA   = 4, -- Molten sulfur/lava cooling inward into volcanic slag
  VOID    = 5, -- Abyssal amethyst ichor
  AETHER  = 6, -- Cold astral cyan-sapphire ectoplasm
}
M.TYPES = TYPES

-- Complete classification of all 47 creatures: { typeId, shadeMin, shadeMax, preferredArchetype? }
-- Archetypes: 0 = Coalesced Pool (0..3), 1 = Directional Spray (4..7), 2 = Fractured Cluster (8..11), 3 = Viscous Clot (12..15)
local ENEMY_BLOOD_MAP = {
  -- 0. CRIMSON — Sangue Carmesim Vivo / Humano / Vampírico
  ZOMBIE           = { TYPES.CRIMSON, 0.20, 0.95, nil },
  ZOMBIE_ALPHA     = { TYPES.CRIMSON, 0.25, 0.95, 0   },
  BAT              = { TYPES.CRIMSON, 0.05, 0.95, nil },
  SHIELDED         = { TYPES.CRIMSON, 0.05, 0.95, nil },
  CHAIN_FLAYER     = { TYPES.CRIMSON, 0.15, 0.95, nil },
  TOLL_BELLRINGER  = { TYPES.CRIMSON, 0.05, 0.85, nil },
  MAIDEN_THORNS    = { TYPES.CRIMSON, 0.15, 0.95, nil },
  DULLAHAN_VANGUARD= { TYPES.CRIMSON, 0.10, 0.90, nil },
  GRAVE_GORGON     = { TYPES.CRIMSON, 0.25, 0.98, 3   },
  CURSED_CHEST     = { TYPES.CRIMSON, 0.10, 0.90, nil },
  BLOOD_GARGOYLE   = { TYPES.CRIMSON, 0.05, 0.95, nil },
  PHALANX_LEADER   = { TYPES.CRIMSON, 0.05, 0.90, nil },
  SIEGE_CAPTAIN    = { TYPES.CRIMSON, 0.05, 0.90, nil },
  BOSS_1           = { TYPES.CRIMSON, 0.05, 0.95, 0   },

  -- 1. PUTRID — Sangue Necrótico / Pútrido
  STALKER          = { TYPES.PUTRID,  0.20, 0.95, 3   },
  PLAGUE_APOTHECARY= { TYPES.PUTRID,  0.00, 0.65, nil },
  MOBILE_HIVE      = { TYPES.PUTRID,  0.05, 0.85, 2   },
  BOSS_5           = { TYPES.PUTRID,  0.15, 0.90, 0   },

  -- 2. INSECT — Hemolinfa / Icor Venenoso (sub-tom esmeralda vs ciano-turquesa)
  TRAIL_CRAWLER    = { TYPES.INSECT,  0.05, 0.42, 3   },
  CRYPT_WEAVER     = { TYPES.INSECT,  0.05, 0.42, nil },
  SPLITTER         = { TYPES.INSECT,  0.58, 0.95, 2   },
  SPLITTER_MINI    = { TYPES.INSECT,  0.58, 0.95, 1   },
  BROOD_MATRIARCH  = { TYPES.INSECT,  0.58, 0.95, 2   },

  -- 3. OIL — Óleo Negro / Fluido Hidráulico & Lama de Concreto
  SHOOTER          = { TYPES.OIL,     0.05, 0.95, nil },
  GOLEM            = { TYPES.OIL,     0.20, 0.95, 3   },
  ARTILLERY_MECH   = { TYPES.OIL,     0.05, 0.95, 0   },

  -- 4. MAGMA — Icor Ígneo / Enxofre Derretido & Escória
  EXPLODER         = { TYPES.MAGMA,   0.05, 0.95, 1   },
  FORGE_PYREGUARD  = { TYPES.MAGMA,   0.05, 0.95, nil },
  BASALT_GARGOYLE  = { TYPES.MAGMA,   0.15, 0.95, 3   },
  FIRE_INCINERATOR = { TYPES.MAGMA,   0.05, 0.95, 1   },
  SEISMIC_SMASHER  = { TYPES.MAGMA,   0.10, 0.95, 0   },
  RUST_COLOSSUS    = { TYPES.MAGMA,   0.15, 0.95, 0   },
  CHAOS_HERALD     = { TYPES.MAGMA,   0.00, 0.85, 0   },
  BOSS_2           = { TYPES.MAGMA,   0.05, 0.95, 0   },
  MAGMA_SLAG       = { TYPES.MAGMA,   0.08, 0.95, 0   },

  -- 5. VOID — Icor do Vazio / Sangue Violeta Abissal
  NECRO            = { TYPES.VOID,    0.05, 0.95, nil },
  SNIPER_CULTIST   = { TYPES.VOID,    0.05, 0.95, nil },
  MIRROR_BANSHEE   = { TYPES.VOID,    0.00, 0.65, 2   },
  SPECTRAL_STALKER = { TYPES.VOID,    0.05, 0.95, 1   },
  HIGH_OCCULTIST   = { TYPES.VOID,    0.05, 0.95, 0   },
  QUANTUM_SLICER   = { TYPES.VOID,    0.10, 0.95, 1   },
  VOID_PRECURSOR   = { TYPES.VOID,    0.05, 0.95, 0   },
  BOSS_4           = { TYPES.VOID,    0.05, 0.95, 0   },

  -- 6. AETHER — Essência Astral / Ectoplasma Ciano
  RUNE_SCRIBE      = { TYPES.AETHER,  0.05, 0.95, nil },
  VOID_SCAVENGER   = { TYPES.AETHER,  0.05, 0.95, 2   },
  RUNIC_WARDEN     = { TYPES.AETHER,  0.05, 0.95, 0   },
  BOSS_3           = { TYPES.AETHER,  0.05, 0.95, 0   },
}

local BOSS_KEY_BY_ID = {
  [1] = "BOSS_1",
  [2] = "BOSS_2",
  [3] = "BOSS_3",
  [4] = "BOSS_4",
  [5] = "BOSS_5",
}

local bloodSplats = {}
for i = 1, MAX_BLOOD_SPLATS do
  bloodSplats[i] = {
    x = 0,
    y = 0,
    rot = 0,
    baseScale = 24,
    variant = 1,
    bloodType = TYPES.CRIMSON,
    shadeVar = 0.5,
    flipY = 1,
    aspectX = 1.0,
    aspectY = 1.0,
    age = 0,
    maxLife = MAX_BLOOD_LIFE,
    hasCustomColor = false,
    cr = 0.4,
    cg = 0.07,
    cb = 0.07,
    ca = 1.0,
  }
end
local bloodCount = 0
local recentV1, recentV2, recentV3 = 0, 0, 0

local atlasImage = nil
local bloodBatch = nil
local renderShader = nil
local variantQuads = {}
local tintedScratch = {}
local tf = love.math.newTransform()
local tintScratch = { 0, 0, 0 }
local lightDirScratch = { -0.55, -0.68, 0.48 }
local lightTintScratch = { 1.0, 1.0, 1.0 }

function M.init(whiteImg)
  if bloodBatch then
    bloodBatch:release()
    bloodBatch = nil
  end
  if atlasImage then
    atlasImage:release()
    atlasImage = nil
  end
  if renderShader then
    renderShader:release()
    renderShader = nil
  end

  renderShader = love.graphics.newShader("src/render/shaders/blood_puddle.glsl")
  lightDirScratch[1], lightDirScratch[2], lightDirScratch[3] = -0.55, -0.68, 0.48
  lightTintScratch[1], lightTintScratch[2], lightTintScratch[3] = 1.0, 1.0, 1.0
  renderShader:send("u_lightDir", lightDirScratch)
  renderShader:send("u_lightTint", lightTintScratch)
  local bakeShader = love.graphics.newShader("src/render/shaders/blood_atlas_bake.glsl")

  local bakeCanvas = love.graphics.newCanvas(ATLAS_W, ATLAS_H, { msaa = 0, dpiscale = 1 })
  bakeCanvas:setFilter("linear", "linear")

  local prevCanvas = love.graphics.getCanvas()
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setCanvas(bakeCanvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setBlendMode("replace", "premultiplied")
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.setShader(bakeShader)
  love.graphics.draw(whiteImg, 0, 0, 0, ATLAS_W, ATLAS_H)
  love.graphics.setShader()
  love.graphics.setCanvas(prevCanvas)
  love.graphics.pop()

  local imgData = bakeCanvas:newImageData()
  atlasImage = love.graphics.newImage(imgData)
  atlasImage:setFilter("linear", "linear")
  atlasImage:setWrap("clamp", "clamp")
  imgData:release()
  bakeCanvas:release()
  bakeShader:release()

  for i = 1, VARIANT_COUNT do
    local col = (i - 1) % ATLAS_COLS
    local row = math_floor((i - 1) / ATLAS_COLS)
    variantQuads[i] = love.graphics.newQuad(col * TILE_SIZE, row * TILE_SIZE, TILE_SIZE, TILE_SIZE, ATLAS_W, ATLAS_H)
  end
end

function M.clear()
  bloodCount = 0
end

function M.getCount()
  return bloodCount
end

function M.getMaxLife()
  return MAX_BLOOD_LIFE
end

function M.getVariantCount()
  return VARIANT_COUNT
end

-- Resolves (bloodTypeId, shadeMin, shadeMax, preferredArchetype) for any enemy/miniboss/boss.
function M.resolveEnemyBloodType(baseType, opts)
  if baseType == "VAMPIRE_GARGOYLE" then
    if opts and opts.gargoyleVariant == 5 then
      return TYPES.VOID, 0.15, 0.95, nil
    end
    return TYPES.CRIMSON, 0.05, 0.95, nil
  end
  local key = baseType
  if not key and opts and opts.bossId then
    key = BOSS_KEY_BY_ID[opts.bossId]
  end
  local entry = key and ENEMY_BLOOD_MAP[key]
  if entry then
    return entry[1], entry[2], entry[3], entry[4]
  end
  return TYPES.CRIMSON, 0.05, 0.95, nil
end

local function pickVariant(preferredArch)
  local baseStart, span
  if preferredArch ~= nil and preferredArch >= 0 and preferredArch <= 3 and math_random() < 0.72 then
    baseStart = preferredArch * 4 + 1
    span = 4
  else
    baseStart = 1
    span = VARIANT_COUNT
  end
  local v = baseStart + math_random(0, span - 1)
  if v == recentV1 or v == recentV2 or v == recentV3 then
    for attempt = 1, 3 do
      local cand = baseStart + ((v - baseStart + attempt) % span)
      if cand ~= recentV1 and cand ~= recentV2 and cand ~= recentV3 then
        v = cand
        break
      end
    end
  end
  recentV3 = recentV2
  recentV2 = recentV1
  recentV1 = v
  return v
end

function M.add(x, y, color, opts)
  local b
  if bloodCount < MAX_BLOOD_SPLATS then
    bloodCount = bloodCount + 1
    b = bloodSplats[bloodCount]
  else
    -- Recycle oldest puddle while preserving oldest -> newest draw order
    b = bloodSplats[1]
    for i = 1, MAX_BLOOD_SPLATS - 1 do
      bloodSplats[i] = bloodSplats[i + 1]
    end
    bloodSplats[MAX_BLOOD_SPLATS] = b
  end

  local hasOpts = opts ~= nil
  local bloodType, shadeMin, shadeMax, prefArch
  if hasOpts and opts.bloodType ~= nil then
    if type(opts.bloodType) == "string" then
      bloodType = TYPES[opts.bloodType] or TYPES.CRIMSON
    else
      bloodType = math_max(0, math_min(6, math_floor(opts.bloodType)))
    end
    shadeMin = opts.shadeMin or 0.05
    shadeMax = opts.shadeMax or 0.95
    prefArch = opts.archetype
  elseif hasOpts and (opts.baseType or opts.bossId) then
    bloodType, shadeMin, shadeMax, prefArch = M.resolveEnemyBloodType(opts.baseType, opts)
    if opts.archetype ~= nil then
      prefArch = opts.archetype
    end
  else
    bloodType, shadeMin, shadeMax = TYPES.CRIMSON, 0.05, 0.95
    prefArch = hasOpts and opts.archetype or nil
  end

  local v
  if hasOpts and opts.variant ~= nil then
    v = math_max(1, math_min(VARIANT_COUNT, math_floor(opts.variant)))
  else
    v = pickVariant(prefArch)
  end

  local sizeJitter = 0.76 + math_random() * 0.50
  local baseScale
  if hasOpts then
    local rad = opts.radius or 14
    if rad <= 10 then
      baseScale = 19 * sizeJitter
    elseif rad <= 18 then
      baseScale = 27 * sizeJitter
    else
      baseScale = 34 * sizeJitter
    end
    if opts.isBoss then
      baseScale = baseScale * 1.55
    elseif opts.isMiniBoss then
      baseScale = baseScale * 1.38
    elseif opts.isElite then
      baseScale = baseScale * 1.18
    end
    if opts.scale then
      baseScale = baseScale * opts.scale
    end
  else
    baseScale = 27 * sizeJitter
  end

  local rot
  if hasOpts and opts.angle ~= nil then
    rot = opts.angle + (math_random() - 0.5) * 0.65
  else
    rot = math_random() * TAU
  end

  local jitter = (hasOpts and opts.jitter) or 8
  b.x = (x or 0) + (math_random() - 0.5) * jitter
  b.y = (y or 0) + (math_random() - 0.5) * jitter
  b.rot = rot
  b.baseScale = baseScale
  b.variant = v
  b.bloodType = bloodType
  b.shadeVar = shadeMin + math_random() * (shadeMax - shadeMin)
  b.flipY = (math_random() < 0.5) and 1 or -1
  b.aspectX = 0.82 + math_random() * 0.40
  b.aspectY = 0.82 + math_random() * 0.40
  b.age = (hasOpts and opts.initialAge) or 0
  b.maxLife = (hasOpts and opts.maxLife) or MAX_BLOOD_LIFE

  if color then
    local cr, cg, cb, ca = vg.hex(color)
    b.hasCustomColor = true
    b.cr, b.cg, b.cb, b.ca = cr, cg, cb, ca
  else
    b.hasCustomColor = false
    b.cr, b.cg, b.cb, b.ca = 0.4, 0.07, 0.07, 1.0
  end
end

function M.update(dt)
  if bloodCount == 0 or not dt or dt <= 0 then return end
  local write = 1
  for i = 1, bloodCount do
    local b = bloodSplats[i]
    local newAge = b.age + dt
    b.age = newAge
    if newAge < b.maxLife then
      if write ~= i then
        local dead = bloodSplats[write]
        bloodSplats[write] = b
        bloodSplats[i] = dead
      end
      write = write + 1
    end
  end
  bloodCount = write - 1
end

function M.render(cam, alphaMul)
  if bloodCount == 0 or not atlasImage or not renderShader then return end
  local left = cam.x - 110
  local right = cam.x + cam.camViewW + 110
  local top = cam.y - 110
  local bottom = cam.y + cam.camViewH + 110
  local aMul = alphaMul or 1.0

  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setShader(renderShader)
  renderShader:send("u_useTint", 0)
  if graphicsQuality.isDynamicLightingEnabled() then
    local ssMod = package.loaded["src.render.shadowSystem"]
    local lsMod = package.loaded["src.render.lightingSystem"]
    if ssMod and ssMod.getActiveShadowParams then
      local skewX, flatY = ssMod.getActiveShadowParams()
      lightDirScratch[1] = -skewX
      lightDirScratch[2] = -(0.52 + flatY * 0.45)
      lightDirScratch[3] = 0.50
    else
      lightDirScratch[1], lightDirScratch[2], lightDirScratch[3] = -0.55, -0.68, 0.48
    end
    if lsMod and lsMod.getActiveLightingParams then
      local _, _, _, sr, sg, sb = lsMod.getActiveLightingParams()
      lightTintScratch[1], lightTintScratch[2], lightTintScratch[3] = sr, sg, sb
    else
      lightTintScratch[1], lightTintScratch[2], lightTintScratch[3] = 1.0, 1.0, 1.0
    end
  else
    lightDirScratch[1], lightDirScratch[2], lightDirScratch[3] = -0.55, -0.68, 0.48
    lightTintScratch[1], lightTintScratch[2], lightTintScratch[3] = 1.0, 1.0, 1.0
  end
  renderShader:send("u_lightDir", lightDirScratch)
  renderShader:send("u_lightTint", lightTintScratch)

  local tintActive = false
  local tintedN = 0
  local halfTile = TILE_SIZE * 0.5
  local fadeSpan = math_max(0.001, MAX_BLOOD_LIFE - FADE_START)

  if not bloodBatch and atlasImage then
    bloodBatch = love.graphics.newSpriteBatch(atlasImage, MAX_BLOOD_SPLATS, "stream")
  end
  if bloodBatch then bloodBatch:clear() end

  for i = 1, bloodCount do
    local b = bloodSplats[i]
    local age = b.age
    local maxLife = b.maxLife
    if age < maxLife and b.x >= left and b.x <= right and b.y >= top and b.y <= bottom then
      local growT = math_min(1, age / GROW_DURATION)
      local inv = 1 - growT
      local growScale = 0.65 + 0.35 * (1 - inv * inv * inv)

      local dryness = math_max(0, math_min(1, (age - DRY_START) / DRY_DURATION))
      local fadeStart = (maxLife == MAX_BLOOD_LIFE) and FADE_START or (maxLife * 0.70)
      local span = (maxLife == MAX_BLOOD_LIFE) and fadeSpan or math_max(0.001, maxLife - fadeStart)
      local fade = (age <= fadeStart) and 1.0 or math_max(0, (maxLife - age) / span)
      local effFade = fade * aMul * (b.hasCustomColor and b.ca or 1.0)

      if effFade > 0.001 then
        if b.hasCustomColor then
          tintedN = tintedN + 1
          tintedScratch[tintedN] = b
        else
          local rotNorm = ((b.rot % TAU) + TAU) % TAU / TAU
          local gPacked = (b.bloodType + 0.12 + b.shadeVar * 0.76) / 8.0
          local bPacked = ((b.flipY < 0) and 0.5 or 0.0) + (rotNorm * 0.48 + 0.01)
          local s = (b.baseScale * growScale) / halfTile
          tf:reset()
          tf:translate(b.x, b.y)
          tf:scale(1, GROUND_Y_SQUASH)
          tf:rotate(b.rot)
          tf:scale(s * b.aspectX, s * b.aspectY * b.flipY)
          tf:translate(-halfTile, -halfTile)
          if bloodBatch then
            bloodBatch:setColor(dryness, gPacked, bPacked, effFade)
            bloodBatch:add(variantQuads[b.variant], tf)
          else
            love.graphics.setColor(dryness, gPacked, bPacked, effFade)
            love.graphics.draw(atlasImage, variantQuads[b.variant], tf)
          end
        end
      end
    end
  end

  if bloodBatch and bloodBatch:getCount() > 0 then
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(bloodBatch)
  end

  for ti = 1, tintedN do
    local b = tintedScratch[ti]
    tintedScratch[ti] = nil
    local age = b.age
    local maxLife = b.maxLife
    local growT = math_min(1, age / GROW_DURATION)
    local inv = 1 - growT
    local growScale = 0.65 + 0.35 * (1 - inv * inv * inv)
    local dryness = math_max(0, math_min(1, (age - DRY_START) / DRY_DURATION))
    local fadeStart = (maxLife == MAX_BLOOD_LIFE) and FADE_START or (maxLife * 0.70)
    local span = (maxLife == MAX_BLOOD_LIFE) and fadeSpan or math_max(0.001, maxLife - fadeStart)
    local fade = (age <= fadeStart) and 1.0 or math_max(0, (maxLife - age) / span)
    local effFade = fade * aMul * (b.ca or 1.0)
    local rotNorm = ((b.rot % TAU) + TAU) % TAU / TAU
    local gPacked = (b.bloodType + 0.12 + b.shadeVar * 0.76) / 8.0
    local bPacked = ((b.flipY < 0) and 0.5 or 0.0) + (rotNorm * 0.48 + 0.01)
    local s = (b.baseScale * growScale) / halfTile
    tf:reset()
    tf:translate(b.x, b.y)
    tf:scale(1, GROUND_Y_SQUASH)
    tf:rotate(b.rot)
    tf:scale(s * b.aspectX, s * b.aspectY * b.flipY)
    tf:translate(-halfTile, -halfTile)
    tintScratch[1], tintScratch[2], tintScratch[3] = b.cr, b.cg, b.cb
    renderShader:send("u_useTint", 1)
    renderShader:send("u_tintColor", tintScratch)
    tintActive = true
    love.graphics.setColor(dryness, gPacked, bPacked, effFade)
    love.graphics.draw(atlasImage, variantQuads[b.variant], tf)
  end

  if tintActive then
    renderShader:send("u_useTint", 0)
  end
  love.graphics.setShader()
  love.graphics.setColor(1, 1, 1, 1)
end

return M
