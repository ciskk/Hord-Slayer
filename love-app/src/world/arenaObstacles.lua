-- Deterministic Arena Obstacles & Structures (Single Source of Truth)
-- Dual hitboxes:
--   s.foot  -> narrow ground-contact footprint for smooth player/mob movement & steering
--   s.body  -> chest-height volume for analytical swept projectile hits & LOS
-- Active ONLY in the 4 horde arenas: CEMETERY, DESERT, HIGHLANDS, SANCTUARY.
-- Boss arenas (VAMPIRE, MONOLITH, REAPER, ABYSS) and nil return empty/disabled.

local mathCore = require("src.core.math")

local M = {}

local math_floor = math.floor
local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_min = math.min
local math_max = math.max
local math_sqrt = math.sqrt
local math_atan2 = math.atan2
local table_sort = table.sort
local terrainHash = mathCore.terrainHash

local CHUNK = 384
local CACHE_LIMIT = 128

M.CHUNK = CHUNK
M.SCENERY_SPAWN_CLEAR_SQ = 145 * 145
M.LANDMARK_SPAWN_CLEAR_SQ = 275 * 275

local ALIASES = {
  IVORY_OSSUARY = "CEMETERY",
  CRIMSON_SALT = "DESERT",
  ECLIPSE_BASILICA = "SANCTUARY",
  INDUSTRIAL = "CEMETERY",
}

local HORDE_THEMES = {
  CEMETERY = true,
  DESERT = true,
  ASHLANDS = true,
  HIGHLANDS = true,
  SANCTUARY = true,
}

local THEME_SEEDS = {
  CEMETERY = 11,
  DESERT = 37,
  ASHLANDS = 43,
  HIGHLANDS = 59,
  SANCTUARY = 83,
}

local chunkCacheByTheme = {}
local chunkEntries = {}
local lruStamp = 0
local visibleScratch = {}
local seenScratch = {}
local visCacheGen = 1
local lastVisTheme = nil
local lastVisX, lastVisY, lastVisW, lastVisH = nil, nil, nil, nil
local lastVisGen = 0
local lastVisCount = 0

local function mod(n, d)
  return ((n % d) + d) % d
end

function M.resolveTheme(theme)
  if not theme then return nil end
  return ALIASES[theme] or theme
end

function M.isThemeEnabled(theme)
  local r = M.resolveTheme(theme)
  return r ~= nil and HORDE_THEMES[r] == true
end

function M.pathDistance(x, y)
  local trail = y - math_sin(x / 390) * 86 - math_sin(x / 970) * 75
  local branch = x - 220 - math_sin(y / 490) * 115
  return math_min(
    math_abs(mod(trail + 600, 1200) - 600),
    math_abs(mod(branch + 850, 1700) - 850) * 1.3
  )
end

function M.isInsideSpawnClearing(x, y, isLandmark)
  local d2 = x * x + y * y
  if isLandmark then
    return d2 < M.LANDMARK_SPAWN_CLEAR_SQ
  end
  return d2 < M.SCENERY_SPAWN_CLEAR_SQ
end

-- Landmark exclusion bounds check (prevents any 133px-grid scenery prop/bush from overlapping a landmark)
local function collectLandmarkBoxes(theme, ox, oy, pad)
  local seed = THEME_SEEDS[theme] or 11
  local boxes = {}
  local lMinGy = math_floor((oy - 380 - pad) / 800)
  local lMaxGy = math_floor((oy + CHUNK + 380 + pad) / 800)
  local lMinGx = math_floor((ox - 380 - pad) / 960)
  local lMaxGx = math_floor((ox + CHUNK + 380 + pad) / 960)
  for gy = lMinGy, lMaxGy do
    for gx = lMinGx, lMaxGx do
      local h = terrainHash(gx, gy, seed + 10)
      local lx = gx * 960 + 350 + h * 130
      local ly = gy * 800 + 170 + terrainHash(gx, gy, seed + 11) * 100
      if not M.isInsideSpawnClearing(lx, ly, true) then
        boxes[#boxes + 1] = {
          lx = lx, ly = ly, h = h, gx = gx, gy = gy,
          minX = lx - 180, minY = ly - 118, maxX = lx + 190, maxY = ly + 128,
        }
      end
    end
  end
  return boxes
end

local function pointInAnyBox(boxes, x, y)
  for i = 1, #boxes do
    local b = boxes[i]
    if x >= b.minX and x <= b.maxX and y >= b.minY and y <= b.maxY then
      return true
    end
  end
  return false
end

function M.isInsideLandmarkExclusion(theme, x, y)
  local rTheme = M.resolveTheme(theme)
  if not rTheme or not HORDE_THEMES[rTheme] then return false end
  local seed = THEME_SEEDS[rTheme] or 11
  local lMinGy = math_floor((y - 220) / 800)
  local lMaxGy = math_floor((y + 220) / 800)
  local lMinGx = math_floor((x - 240) / 960)
  local lMaxGx = math_floor((x + 240) / 960)
  for gy = lMinGy, lMaxGy do
    for gx = lMinGx, lMaxGx do
      local h = terrainHash(gx, gy, seed + 10)
      local lx = gx * 960 + 350 + h * 130
      local ly = gy * 800 + 170 + terrainHash(gx, gy, seed + 11) * 100
      if not M.isInsideSpawnClearing(lx, ly, true) then
        if x >= lx - 180 and x <= lx + 190 and y >= ly - 118 and y <= ly + 128 then
          return true
        end
      end
    end
  end
  return false
end

-- Shape constructors
local function makeCircle(x, y, r)
  return {
    shape = "circle",
    x = x, y = y, r = r,
    minX = x - r, minY = y - r, maxX = x + r, maxY = y + r,
  }
end

local function makeRaabb(minX, minY, maxX, maxY, cornerR)
  local hw = (maxX - minX) * 0.5
  local hh = (maxY - minY) * 0.5
  local cr = math_max(0, math_min(cornerR or 4, hw - 0.5, hh - 0.5))
  return {
    shape = "raabb",
    minX = minX, minY = minY, maxX = maxX, maxY = maxY,
    cornerR = cr,
  }
end

local function makeCapsule(x1, y1, x2, y2, r)
  return {
    shape = "capsule",
    x1 = x1, y1 = y1, x2 = x2, y2 = y2, r = r,
    minX = math_min(x1, x2) - r, minY = math_min(y1, y2) - r,
    maxX = math_max(x1, x2) + r, maxY = math_max(y1, y2) + r,
  }
end

local function mergeBounds(a, b, x, y, padX, padY)
  local minX = x - (padX or 24)
  local minY = y - (padY or 24)
  local maxX = x + (padX or 24)
  local maxY = y + (padY or 24)
  if a then
    if a.minX < minX then minX = a.minX end
    if a.minY < minY then minY = a.minY end
    if a.maxX > maxX then maxX = a.maxX end
    if a.maxY > maxY then maxY = a.maxY end
  end
  if b then
    if b.minX < minX then minX = b.minX end
    if b.minY < minY then minY = b.minY end
    if b.maxX > maxX then maxX = b.maxX end
    if b.maxY > maxY then maxY = b.maxY end
  end
  return minX, minY, maxX, maxY
end

local function addStruct(list, s)
  local minX, minY, maxX, maxY = mergeBounds(s.foot, s.body, s.x, s.y, s.visPadX, s.visPadY)
  if s.occludeRect then
    local r = s.occludeRect
    if r.minX < minX then minX = r.minX end
    if r.minY < minY then minY = r.minY end
    if r.maxX > maxX then maxX = r.maxX end
    if r.maxY > maxY then maxY = r.maxY end
  end
  s.visMinX, s.visMinY, s.visMaxX, s.visMaxY = minX, minY, maxX, maxY
  -- Compatibility flat fields for legacy consumers reading structure.minX / .shape directly
  if s.foot then
    s.shape = s.foot.shape
    s.minX, s.minY, s.maxX, s.maxY = s.foot.minX, s.foot.minY, s.foot.maxX, s.foot.maxY
    if s.foot.shape == "circle" then s.r = s.foot.r end
  else
    s.minX, s.minY, s.maxX, s.maxY = minX, minY, maxX, maxY
  end
  list[#list + 1] = s
end

-- Exact calibrated structure builders (matching structureRenderer.lua pixel-for-pixel)
local function addOak(list, id, x, y, sz)
  local footR = 10 + math_max(0, sz - 43) * 0.10
  addStruct(list, {
    id = id, kind = "oak", x = x, y = y, baseY = y + 3, size = sz,
    material = "wood", tall = true,
    visPadX = sz * 0.85, visPadY = sz * 1.52,
    occludeRect = { minX = x - sz * 0.78, minY = y - sz * 1.48, maxX = x + sz * 0.78, maxY = y + 4 },
    foot = makeCircle(x, y + 1, footR),
    body = makeRaabb(x - 10, y - sz * 0.48, x + 10, y + 4, 4),
  })
end

local function addPine(list, id, x, y, sz)
  local footR = 8 + math_max(0, sz - 45) * 0.08
  addStruct(list, {
    id = id, kind = "pine", x = x, y = y, baseY = y + 3, size = sz,
    material = "wood", tall = true,
    visPadX = sz * 0.68, visPadY = sz * 1.44,
    occludeRect = { minX = x - sz * 0.62, minY = y - sz * 1.38, maxX = x + sz * 0.62, maxY = y + 4 },
    foot = makeCircle(x, y + 1, footR),
    body = makeRaabb(x - 9, y - sz * 0.46, x + 9, y + 4, 4),
  })
end

local function addGrave(list, id, x, y, seed)
  addStruct(list, {
    id = id, kind = "grave", x = x, y = y, baseY = y + 3, seed = seed or 0.5,
    material = "stone", tall = false,
    visPadX = 20, visPadY = 38,
    foot = makeRaabb(x - 11, y - 5, x + 10, y + 5, 4),
    body = makeRaabb(x - 12, y - 28, x + 11, y + 4, 4),
  })
end

local function addTomb(list, id, tx, ty)
  addStruct(list, {
    id = id, kind = "tomb", x = tx, y = ty, baseY = ty + 43,
    material = "stone", tall = false,
    visPadX = 36, visPadY = 56,
    foot = makeRaabb(tx - 23, ty + 10, tx + 23, ty + 44, 5),
    body = makeRaabb(tx - 24, ty - 14, tx + 24, ty + 44, 5),
  })
end

local function addMausoleum(list, id, lx, ly)
  local mx, my = lx + 108, ly - 42
  addStruct(list, {
    id = id, kind = "mausoleum", x = mx, y = my, baseY = ly + 7,
    material = "stone", tall = true,
    visPadX = 48, visPadY = 58,
    occludeRect = { minX = lx + 68, minY = ly - 80, maxX = lx + 148, maxY = ly + 6 },
    foot = makeRaabb(lx + 80, ly - 16, lx + 136, ly + 8, 5),
    body = makeRaabb(lx + 78, ly - 44, lx + 138, ly + 8, 5),
  })
end

local function addWall(list, id, wx, wy, length, seed)
  local maxX = wx + (length - 1) * 30 + 27
  addStruct(list, {
    id = id, kind = "wall", x = wx, y = wy, baseY = wy + 17, length = length, seed = seed or 11,
    material = "stone", tall = false,
    visPadX = (length * 30) + 16, visPadY = 30,
    foot = makeRaabb(wx + 1, wy - 2, maxX, wy + 18, 4),
    body = makeRaabb(wx + 1, wy - 16, maxX, wy + 18, 4),
  })
end

local function addIronFence(list, id, fx, fy, length)
  addStruct(list, {
    id = id, kind = "iron_fence", x = fx, y = fy, baseY = fy + 1, length = length,
    material = "iron", tall = false,
    visPadX = length + 12, visPadY = 44,
    foot = makeRaabb(fx, fy - 4, fx + length, fy + 3, 2),
    body = makeRaabb(fx, fy - 35, fx + length, fy + 3, 2),
  })
end

local function addArch(list, idPrefix, ax, ay, broken)
  -- Left pillar: ground base foot ONLY (no invisible air-wall 50px up!)
  addStruct(list, {
    id = idPrefix .. ":L", kind = "arch_left", x = ax, y = ay, baseY = ay + 20, broken = broken,
    material = "stone", tall = true,
    visPadX = 62, visPadY = 82,
    foot = makeRaabb(ax - 55, ay - 4, ax - 31, ay + 22, 4),
    body = makeRaabb(ax - 55, ay - 52, ax - 31, ay + 22, 4),
  })
  -- Right pillar: ground base foot ONLY
  addStruct(list, {
    id = idPrefix .. ":R", kind = "arch_right", x = ax, y = ay, baseY = ay + 20, broken = broken,
    material = "stone", tall = true,
    visPadX = 62, visPadY = 82,
    foot = makeRaabb(ax + 31, ay - 4, ax + 55, ay + 22, 4),
    body = makeRaabb(ax + 31, ay - (broken and 22 or 52), ax + 55, ay + 22, 4),
  })
  -- Overhead lintel: walkable 62px doorway & clear projectile pass underneath!
  addStruct(list, {
    id = idPrefix .. ":TOP", kind = "arch_lintel", x = ax, y = ay, baseY = ay + 24, broken = broken,
    material = "stone", tall = true,
    visPadX = 62, visPadY = 114,
    occludeRect = { minX = ax - 58, minY = ay - 108, maxX = ax + 58, maxY = ay + 18 },
    foot = nil,
    body = nil,
  })
end

local function addColumn(list, id, cx, cy, colCount)
  addStruct(list, {
    id = id, kind = "column", x = cx, y = cy, baseY = cy + 13, colCount = colCount or 4,
    material = "stone", tall = true,
    visPadX = 32, visPadY = 110,
    occludeRect = { minX = cx - 24, minY = cy - 104, maxX = cx + 24, maxY = cy + 12 },
    foot = makeRaabb(cx - 20, cy - 8, cx + 21, cy + 14, 5),
    body = makeRaabb(cx - 20, cy - 52, cx + 21, cy + 14, 4),
  })
end

local function addRock(list, id, x, y, sz, seed)
  addStruct(list, {
    id = id, kind = "rock", x = x, y = y, baseY = y + sz * 0.20, size = sz, seed = seed or 0.5,
    material = "stone", tall = false,
    visPadX = sz * 1.15, visPadY = sz * 1.15,
    foot = makeCapsule(x - sz * 0.42, y - sz * 0.12, x + sz * 0.42, y - sz * 0.12, sz * 0.34),
    body = makeCapsule(x - sz * 0.44, y - sz * 0.32, x + sz * 0.44, y - sz * 0.32, sz * 0.46),
  })
end

local function addBlock(list, id, bx, by, bw, bh)
  addStruct(list, {
    id = id, kind = "block", x = bx, y = by, baseY = by + bh + 5, w = bw, h = bh,
    material = "stone", tall = false,
    visPadX = bw + 8, visPadY = bh + 16,
    foot = makeRaabb(bx + 1, by, bx + bw - 2, by + bh + 6, 3),
    body = makeRaabb(bx, by - 4, bx + bw - 1, by + bh + 6, 3),
  })
end

local function addCactus(list, id, x, y, sz, seed, variant)
  local v = variant or 0
  if v == 2 then
    local footR = 12 + math_max(0, sz - 24) * 0.16
    addStruct(list, {
      id = id, kind = "cactus", x = x, y = y, baseY = y + 5,
      size = sz, seed = seed or 0.5, variant = 2,
      material = "cactus", tall = false,
      isHazard = true, hazardKind = "CACTUS",
      visPadX = sz * 0.95, visPadY = sz * 0.95,
      foot = makeCircle(x, y + 1, footR),
      body = makeCircle(x, y - sz * 0.28, footR + 2),
    })
  else
    local footR = 10 + math_max(0, sz - 34) * 0.14
    addStruct(list, {
      id = id, kind = "cactus", x = x, y = y, baseY = y + 4,
      size = sz, seed = seed or 0.5, variant = v,
      material = "cactus", tall = true,
      isHazard = true, hazardKind = "CACTUS",
      visPadX = sz * 0.72, visPadY = sz * 1.20,
      occludeRect = { minX = x - sz * 0.56, minY = y - sz * 1.08, maxX = x + sz * 0.56, maxY = y + 4 },
      foot = makeCircle(x, y + 1, footR),
      body = makeRaabb(x - 10, y - sz * 0.84, x + 10, y + 4, 5),
    })
  end
end

local function addBasaltCluster(list, id, x, y, sz, seed)
  addStruct(list, {
    id = id, kind = "basalt_cluster", x = x, y = y, baseY = y + 7, size = sz, seed = seed or 0.5,
    material = "stone", tall = true,
    visPadX = sz * 1.05, visPadY = sz * 1.45,
    occludeRect = { minX = x - sz * 0.85, minY = y - sz * 1.38, maxX = x + sz * 0.85, maxY = y + 6 },
    foot = makeRaabb(x - sz * 0.58, y - sz * 0.24, x + sz * 0.58, y + 8, 5),
    body = makeRaabb(x - sz * 0.62, y - sz * 0.92, x + sz * 0.62, y + 8, 5),
  })
end

local function addAshBrazier(list, id, x, y, seed)
  addStruct(list, {
    id = id, kind = "ash_brazier", x = x, y = y, baseY = y + 11, seed = seed or 0.5,
    material = "iron", tall = false,
    visPadX = 32, visPadY = 48,
    foot = makeCircle(x, y + 2, 16),
    body = makeRaabb(x - 17, y - 34, x + 17, y + 10, 5),
  })
end

local function addCharredTree(list, id, x, y, sz, seed)
  local footR = 9 + math_max(0, sz - 42) * 0.08
  addStruct(list, {
    id = id, kind = "charred_tree", x = x, y = y, baseY = y + 3, size = sz, seed = seed or 0.5,
    material = "wood", tall = true,
    visPadX = sz * 0.78, visPadY = sz * 1.42,
    occludeRect = { minX = x - sz * 0.68, minY = y - sz * 1.34, maxX = x + sz * 0.68, maxY = y + 4 },
    foot = makeCircle(x, y + 1, footR),
    body = makeRaabb(x - 9, y - sz * 0.55, x + 9, y + 4, 4),
  })
end

local function buildChunkData(theme, cx, cy)
  local ox, oy = cx * CHUNK, cy * CHUNK
  local seed = THEME_SEEDS[theme] or 11
  local allStructs = {}

  -- 1. Build landmarks FIRST and collect their exclusion boxes so scenery NEVER overlaps landmarks!
  local landmarkBoxes = collectLandmarkBoxes(theme, ox, oy, 260)
  for bi = 1, #landmarkBoxes do
    local lm = landmarkBoxes[bi]
    local lx, ly, h = lm.lx, lm.ly, lm.h
    local lp = "lm:" .. theme .. ":" .. lm.gx .. ":" .. lm.gy
    if theme == "CEMETERY" then
      addWall(allStructs, lp .. ":wall", lx - 113, ly - 70, 6, 11)
      addIronFence(allStructs, lp .. ":fence", lx - 80, ly - 80, 100)
      if h < 0.58 then
        addMausoleum(allStructs, lp .. ":maus", lx, ly)
      else
        addOak(allStructs, lp .. ":oak", lx + 118, ly - 17, 60)
        addTomb(allStructs, lp .. ":tomb", lx + 106, ly + 35)
      end
      -- Widened 2x4 grave rows (col * 58, row * 64 -> clean walkable gaps!)
      for row = 0, 1 do
        for col = 0, 3 do
          if terrainHash(col, row, math_floor(h * 99)) > 0.14 then
            local gxPos = lx - 112 + col * 58 + row * 7
            local gyPos = ly + 4 + row * 64
            addGrave(allStructs, lp .. ":g:" .. row .. ":" .. col, gxPos, gyPos, terrainHash(col, row, 41))
          end
        end
      end
    elseif theme == "DESERT" then
      local broken = (h < 0.7)
      addArch(allStructs, lp .. ":arch", lx - 13, ly - 18, broken)
      addWall(allStructs, lp .. ":wall", lx + 41, ly - 45, 4, 17)
      if broken then
        addRock(allStructs, lp .. ":rubR", lx - 13 + 52, ly - 18 + 25, 16, 0.3)
        addBlock(allStructs, lp .. ":rubB", lx - 13 + 67, ly - 18 + 10, 25, 15)
      end
      addCactus(allStructs, lp .. ":cacL", lx - 126, ly + 28, 44 + h * 8, h, (h < 0.5) and 0 or 1)
      addCactus(allStructs, lp .. ":cacR", lx + 152, ly + 42, 28 + h * 5, 1 - h, 2)
    elseif theme == "ASHLANDS" then
      addBasaltCluster(allStructs, lp .. ":bcL", lx - 96, ly - 12, 40 + h * 10, h)
      addBasaltCluster(allStructs, lp .. ":bcR", lx + 98, ly - 24, 44 + (1 - h) * 10, 1 - h)
      addAshBrazier(allStructs, lp .. ":brz", lx + 2, ly + 8, h)
      addWall(allStructs, lp .. ":wall", lx - 56, ly - 64, 4, 43)
      addCharredTree(allStructs, lp .. ":ct", lx - 124, ly + 46, 54 + h * 14, h)
      addRock(allStructs, lp .. ":rk", lx + 126, ly + 42, 18 + h * 6, h)
    elseif theme == "HIGHLANDS" then
      for i = 0, 3 do
        local rsz = 27 + (i % 2) * 12
        addRock(allStructs, lp .. ":br:" .. i, lx - 94 + i * 36, ly - 5 + math_sin(i * 2) * 12, rsz, h)
      end
      addPine(allStructs, lp .. ":pL", lx - 105, ly - 28, 69)
      addPine(allStructs, lp .. ":pR", lx + 90, ly - 8, 83)
      addWall(allStructs, lp .. ":wall", lx - 32, ly + 56, 4, 53)
      addRock(allStructs, lp .. ":cairn", lx + 35, ly + 14, 19, h)
    elseif theme == "SANCTUARY" then
      addColumn(allStructs, lp .. ":cL", lx - 97, ly, 4)
      addColumn(allStructs, lp .. ":cR", lx + 97, ly, 2)
      addArch(allStructs, lp .. ":arch", lx, ly - 20, true)
      addRock(allStructs, lp .. ":rR", lx + 123, ly + 52, 20, h)
      addRock(allStructs, lp .. ":rL", lx - 132, ly + 39, 17, h)
    end
  end

  -- 2. Individual scenery props (skipping spawn clearing AND all landmark exclusion boxes!)
  local margin = 230
  local minGy = math_floor((oy - margin) / 133)
  local maxGy = math_floor((oy + CHUNK + margin) / 133)
  local minGx = math_floor((ox - margin) / 133)
  local maxGx = math_floor((ox + CHUNK + margin) / 133)

  for gy = minGy, maxGy do
    for gx = minGx, maxGx do
      local h = terrainHash(gx, gy, seed + 8)
      local h2 = terrainHash(gx, gy, seed + 9)
      local x = gx * 133 + h * 105
      local y = gy * 133 + h2 * 105
      if M.pathDistance(x, y) >= 85 and h <= 0.48
        and not M.isInsideSpawnClearing(x, y, false)
        and not pointInAnyBox(landmarkBoxes, x, y) then
        local sid = "sc:" .. theme .. ":" .. gx .. ":" .. gy
        if theme == "CEMETERY" then
          if h < 0.14 then
            -- shrub: flat walkable decoration drawn on chunk
          elseif h < 0.27 then
            addGrave(allStructs, sid, x, y, h2)
          elseif h < 0.32 then
            addOak(allStructs, sid, x, y, 43 + h2 * 25)
          end
        elseif theme == "DESERT" then
          if h < 0.19 then
            local sz = 14 + h2 * 23
            if sz >= 16 then
              addRock(allStructs, sid, x, y, sz, h2)
            end
          elseif h < 0.27 then
            addBlock(allStructs, sid, x, y, 22 + h2 * 13, 15)
          elseif h < 0.40 then
            local h3 = terrainHash(gx, gy, seed + 19)
            if h3 < 0.45 then
              addCactus(allStructs, sid, x, y, 38 + h2 * 14, h2, 0)
            elseif h3 < 0.75 then
              addCactus(allStructs, sid, x, y, 34 + h2 * 12, h2, 1)
            else
              addCactus(allStructs, sid, x, y, 24 + h2 * 10, h2, 2)
            end
          end
        elseif theme == "ASHLANDS" then
          if h < 0.14 then
            addCharredTree(allStructs, sid, x, y, 42 + h2 * 24, h2)
          elseif h < 0.25 then
            addBasaltCluster(allStructs, sid, x, y, 26 + h2 * 16, h2)
          elseif h < 0.30 then
            addAshBrazier(allStructs, sid, x, y, h2)
          elseif h < 0.42 then
            local sz = 14 + h2 * 20
            if sz >= 16 then
              addRock(allStructs, sid, x, y, sz, h2)
            end
          end
        elseif theme == "HIGHLANDS" then
          if h < 0.12 then
            addPine(allStructs, sid, x, y, 45 + h2 * 36)
          elseif h < 0.28 then
            local sz = 14 + h2 * 27
            if sz >= 17 then
              addRock(allStructs, sid, x, y, sz, h2)
            end
          end
        elseif theme == "SANCTUARY" then
          if h < 0.1 then
            -- shrub: flat walkable decoration
          elseif h < 0.26 then
            addBlock(allStructs, sid, x, y, 22 + h2 * 16, 18)
          elseif h < 0.36 then
            local sz = 7 + h2 * 10
            if sz >= 14 then
              addRock(allStructs, sid, x, y, sz, h2)
            end
          end
        end
      end
    end
  end

  -- Partition into chunk-overlapping lists
  local cStructs = {}
  local cObs = {}
  local cBodies = {}
  local cHazards = {}
  local pad = 16
  for i = 1, #allStructs do
    local s = allStructs[i]
    if s.visMaxX >= ox - pad and s.visMinX <= ox + CHUNK + pad
      and s.visMaxY >= oy - pad and s.visMinY <= oy + CHUNK + pad then
      cStructs[#cStructs + 1] = s
    end
    if s.foot then
      local f = s.foot
      if f.maxX >= ox - pad and f.minX <= ox + CHUNK + pad
        and f.maxY >= oy - pad and f.minY <= oy + CHUNK + pad then
        cObs[#cObs + 1] = s
        if s.isHazard then
          cHazards[#cHazards + 1] = s
        end
      end
    end
    if s.body then
      local b = s.body
      if b.maxX >= ox - pad and b.minX <= ox + CHUNK + pad
        and b.maxY >= oy - pad and b.minY <= oy + CHUNK + pad then
        cBodies[#cBodies + 1] = s
      end
    end
  end

  return { structs = cStructs, obs = cObs, bodies = cBodies, hazards = cHazards }
end

local function getChunkData(theme, cx, cy)
  local rTheme = M.resolveTheme(theme)
  if not rTheme or not HORDE_THEMES[rTheme] then return nil end
  lruStamp = lruStamp + 1
  local tMap = chunkCacheByTheme[rTheme]
  if tMap then
    local col = tMap[cx]
    if col then
      local entry = col[cy]
      if entry then
        entry.lastUsed = lruStamp
        return entry.data
      end
    end
  end

  local data = buildChunkData(rTheme, cx, cy)
  if #chunkEntries >= CACHE_LIMIT then
    local evictIdx = 1
    local oldestStamp = chunkEntries[1].lastUsed
    for i = 2, #chunkEntries do
      local st = chunkEntries[i].lastUsed
      if st < oldestStamp then
        oldestStamp = st
        evictIdx = i
      end
    end
    local old = chunkEntries[evictIdx]
    local oldT = chunkCacheByTheme[old.theme]
    if oldT and oldT[old.cx] then
      oldT[old.cx][old.cy] = nil
    end
    local entry = { theme = rTheme, cx = cx, cy = cy, data = data, lastUsed = lruStamp }
    chunkEntries[evictIdx] = entry
    if not tMap then
      tMap = {}
      chunkCacheByTheme[rTheme] = tMap
    end
    local col = tMap[cx]
    if not col then
      col = {}
      tMap[cx] = col
    end
    col[cy] = entry
    return data
  end

  if not tMap then
    tMap = {}
    chunkCacheByTheme[rTheme] = tMap
  end
  local col = tMap[cx]
  if not col then
    col = {}
    tMap[cx] = col
  end
  local entry = { theme = rTheme, cx = cx, cy = cy, data = data, lastUsed = lruStamp }
  col[cy] = entry
  chunkEntries[#chunkEntries + 1] = entry
  return data
end

function M.getCacheSize()
  return #chunkEntries
end

function M.clearCache()
  chunkCacheByTheme = {}
  chunkEntries = {}
  lruStamp = 0
  visCacheGen = visCacheGen + 1
  lastVisTheme = nil
  lastVisCount = 0
end

function M.getChunkObstacles(theme, cx, cy)
  local d = getChunkData(theme, cx, cy)
  return d and d.obs or {}
end

function M.getChunkTallStructures(theme, cx, cy)
  local d = getChunkData(theme, cx, cy)
  if not d then return {} end
  local out = {}
  for i = 1, #d.structs do
    if d.structs[i].tall then out[#out + 1] = d.structs[i] end
  end
  return out
end

local function sortByBaseY(a, b)
  if a.baseY ~= b.baseY then return a.baseY < b.baseY end
  return a.id < b.id
end

function M.getVisibleStructures(theme, cam, outList)
  local out = outList or visibleScratch
  local n = 0
  if not cam or not M.isThemeEnabled(theme) then
    for i = #out, 1, -1 do out[i] = nil end
    return out, 0
  end
  local rTheme = M.resolveTheme(theme)
  local camX = cam.x or 0
  local camY = cam.y or 0
  local camW = cam.camViewW or 1024
  local camH = cam.camViewH or 720
  if not outList and lastVisGen == visCacheGen and lastVisTheme == rTheme
    and lastVisX == camX and lastVisY == camY and lastVisW == camW and lastVisH == camH then
    return visibleScratch, lastVisCount
  end

  local vMinX = camX - 96
  local vMaxX = camX + camW + 96
  local vMinY = camY - 110
  local vMaxY = camY + camH + 150
  local minCx = math_floor(vMinX / CHUNK)
  local maxCx = math_floor(vMaxX / CHUNK)
  local minCy = math_floor(vMinY / CHUNK)
  local maxCy = math_floor(vMaxY / CHUNK)

  for k in pairs(seenScratch) do seenScratch[k] = nil end
  for cy = minCy, maxCy do
    for cx = minCx, maxCx do
      local data = getChunkData(rTheme, cx, cy)
      if data then
        local st = data.structs
        for i = 1, #st do
          local s = st[i]
          if not seenScratch[s.id] then
            if s.visMaxX >= vMinX and s.visMinX <= vMaxX and s.visMaxY >= vMinY and s.visMinY <= vMaxY then
              seenScratch[s.id] = true
              n = n + 1
              out[n] = s
            end
          end
        end
      end
    end
  end
  for i = n + 1, #out do out[i] = nil end
  if n > 1 then table_sort(out, sortByBaseY) end
  if not outList then
    lastVisGen = visCacheGen
    lastVisTheme = rTheme
    lastVisX, lastVisY, lastVisW, lastVisH = camX, camY, camW, camH
    lastVisCount = n
  end
  return out, n
end

-- ============================================================================
-- Exact Movement Push-Out: Circle, Rounded-AABB (raabb), Horizontal Capsule
-- ============================================================================
local function pushCircleOutOfCircle(cx, cy, cr, x, y, r)
  local dx, dy = x - cx, y - cy
  local minD = r + cr
  local d2 = dx * dx + dy * dy
  if d2 < minD * minD then
    local d = math_sqrt(d2)
    local nx, ny
    if d > 0.0001 then nx, ny = dx / d, dy / d else nx, ny = 1, 0 end
    local pen = minD - d
    return x + nx * pen, y + ny * pen, true, nx, ny
  end
  return x, y, false, 0, 0
end

local function pushCircleOutOfRaabb(sh, x, y, r)
  local cr = sh.cornerR or 0
  local iminX, imaxX = sh.minX + cr, sh.maxX - cr
  local iminY, imaxY = sh.minY + cr, sh.maxY - cr
  local effR = r + cr
  local cx = math_max(iminX, math_min(imaxX, x))
  local cy = math_max(iminY, math_min(imaxY, y))
  local dx, dy = x - cx, y - cy
  local d2 = dx * dx + dy * dy
  if d2 < effR * effR then
    if d2 > 0.0001 then
      local d = math_sqrt(d2)
      local nx, ny = dx / d, dy / d
      local pen = effR - d
      return x + nx * pen, y + ny * pen, true, nx, ny
    else
      local dLeft = x - iminX
      local dRight = imaxX - x
      local dTop = y - iminY
      local dBot = imaxY - y
      local m = math_min(dLeft, dRight, dTop, dBot)
      if m == dLeft then return sh.minX - r, y, true, -1, 0
      elseif m == dRight then return sh.maxX + r, y, true, 1, 0
      elseif m == dTop then return x, sh.minY - r, true, 0, -1
      else return x, sh.maxY + r, true, 0, 1 end
    end
  end
  return x, y, false, 0, 0
end

local function pushCircleOutOfShape(sh, x, y, r)
  local sp = sh.shape
  if sp == "circle" then
    return pushCircleOutOfCircle(sh.x, sh.y, sh.r, x, y, r)
  elseif sp == "capsule" then
    local _, qx, qy = mathCore.distToSegment(x, y, sh.x1, sh.y1, sh.x2, sh.y2)
    return pushCircleOutOfCircle(qx, qy, sh.r, x, y, r)
  else
    return pushCircleOutOfRaabb(sh, x, y, r)
  end
end

local function pointHitsShape(sh, px, py, r)
  if px + r < sh.minX or px - r > sh.maxX or py + r < sh.minY or py - r > sh.maxY then
    return false
  end
  local sp = sh.shape
  if sp == "circle" then
    local dx, dy = px - sh.x, py - sh.y
    local rr = r + sh.r
    return dx * dx + dy * dy <= rr * rr
  elseif sp == "capsule" then
    local d = mathCore.distToSegment(px, py, sh.x1, sh.y1, sh.x2, sh.y2)
    return d <= (sh.r + r)
  else
    local cr = sh.cornerR or 0
    local cx = math_max(sh.minX + cr, math_min(sh.maxX - cr, px))
    local cy = math_max(sh.minY + cr, math_min(sh.maxY - cr, py))
    local dx, dy = px - cx, py - cy
    local effR = r + cr
    return dx * dx + dy * dy <= effR * effR
  end
end

-- ============================================================================
-- Exact Analytical Swept Segment Intersection (zero bullet tunneling!)
-- Returns t in [0,1], hx, hy, nx, ny or nil
-- ============================================================================
local function segmentVsCircle(x0, y0, x1, y1, cx, cy, R)
  local dx, dy = x1 - x0, y1 - y0
  local fx, fy = x0 - cx, y0 - cy
  local a = dx * dx + dy * dy
  if a < 1e-8 then
    local d2 = fx * fx + fy * fy
    if d2 <= R * R then
      local d = math_sqrt(d2)
      local nx, ny = (d > 1e-5) and (fx / d) or 1, (d > 1e-5) and (fy / d) or 0
      return 0, x0, y0, nx, ny
    end
    return nil
  end
  local b = 2 * (fx * dx + fy * dy)
  local c = fx * fx + fy * fy - R * R
  if c <= 0 then
    local d = math_sqrt(fx * fx + fy * fy)
    local nx, ny = (d > 1e-5) and (fx / d) or -dx / math_sqrt(a), (d > 1e-5) and (fy / d) or -dy / math_sqrt(a)
    return 0, x0, y0, nx, ny
  end
  local disc = b * b - 4 * a * c
  if disc < 0 then return nil end
  local t = (-b - math_sqrt(disc)) / (2 * a)
  if t < 0 or t > 1 then return nil end
  local hx, hy = x0 + dx * t, y0 + dy * t
  local nx, ny = hx - cx, hy - cy
  local nl = math_sqrt(nx * nx + ny * ny)
  if nl > 1e-5 then nx, ny = nx / nl, ny / nl else nx, ny = 0, -1 end
  return t, hx, hy, nx, ny
end

local function segmentVsAABB(x0, y0, x1, y1, minX, minY, maxX, maxY)
  local dx, dy = x1 - x0, y1 - y0
  local tmin, tmax = 0, 1
  local hitNx, hitNy = 0, -1

  if math_abs(dx) < 1e-8 then
    if x0 < minX or x0 > maxX then return nil end
  else
    local inv = 1 / dx
    local t1 = (minX - x0) * inv
    local t2 = (maxX - x0) * inv
    local nx = -1
    if t1 > t2 then t1, t2 = t2, t1; nx = 1 end
    if t1 > tmin then tmin = t1; hitNx, hitNy = nx, 0 end
    if t2 < tmax then tmax = t2 end
    if tmin > tmax then return nil end
  end

  if math_abs(dy) < 1e-8 then
    if y0 < minY or y0 > maxY then return nil end
  else
    local inv = 1 / dy
    local t1 = (minY - y0) * inv
    local t2 = (maxY - y0) * inv
    local ny = -1
    if t1 > t2 then t1, t2 = t2, t1; ny = 1 end
    if t1 > tmin then tmin = t1; hitNx, hitNy = 0, ny end
    if t2 < tmax then tmax = t2 end
    if tmin > tmax then return nil end
  end

  if tmin < 0 or tmin > 1 then return nil end
  if tmin == 0 then
    -- Started inside box: pick outward face normal
    local dL, dR, dT, dB = x0 - minX, maxX - x0, y0 - minY, maxY - y0
    local m = math_min(dL, dR, dT, dB)
    if m == dL then hitNx, hitNy = -1, 0
    elseif m == dR then hitNx, hitNy = 1, 0
    elseif m == dT then hitNx, hitNy = 0, -1
    else hitNx, hitNy = 0, 1 end
  end
  return tmin, x0 + dx * tmin, y0 + dy * tmin, hitNx, hitNy
end

local function segmentVsShape(sh, x0, y0, x1, y1, r)
  local sp = sh.shape
  if sp == "circle" then
    return segmentVsCircle(x0, y0, x1, y1, sh.x, sh.y, sh.r + r)
  elseif sp == "capsule" then
    local R = sh.r + r
    local bestT, bestX, bestY, bestNx, bestNy = nil, nil, nil, nil, nil
    -- Middle rectangle between capsule ends (horizontal capsule)
    local tR, hxR, hyR, nxR, nyR = segmentVsAABB(x0, y0, x1, y1, math_min(sh.x1, sh.x2), sh.y1 - R, math_max(sh.x1, sh.x2), sh.y1 + R)
    if tR and (not bestT or tR < bestT) then bestT, bestX, bestY, bestNx, bestNy = tR, hxR, hyR, nxR, nyR end
    local t1, hx1, hy1, nx1, ny1 = segmentVsCircle(x0, y0, x1, y1, sh.x1, sh.y1, R)
    if t1 and (not bestT or t1 < bestT) then bestT, bestX, bestY, bestNx, bestNy = t1, hx1, hy1, nx1, ny1 end
    local t2, hx2, hy2, nx2, ny2 = segmentVsCircle(x0, y0, x1, y1, sh.x2, sh.y2, R)
    if t2 and (not bestT or t2 < bestT) then bestT, bestX, bestY, bestNx, bestNy = t2, hx2, hy2, nx2, ny2 end
    return bestT, bestX, bestY, bestNx, bestNy
  else
    return segmentVsAABB(x0, y0, x1, y1, sh.minX - r, sh.minY - r, sh.maxX + r, sh.maxY + r)
  end
end

-- ============================================================================
-- Public Runtime API
-- ============================================================================
function M.hasThemeHazards(theme)
  return M.resolveTheme(theme) == "DESERT"
end

function M.findTouchingHazard(theme, x, y, radius, margin)
  if type(x) ~= "number" or type(y) ~= "number" or x ~= x or y ~= y then
    return nil, 0, 0
  end
  if not M.hasThemeHazards(theme) then
    return nil, 0, 0
  end
  local effR = (radius or 14) + (margin or 2.5)
  local minCx = math_floor((x - effR - 2) / CHUNK)
  local maxCx = math_floor((x + effR + 2) / CHUNK)
  local minCy = math_floor((y - effR - 2) / CHUNK)
  local maxCy = math_floor((y + effR + 2) / CHUNK)
  for cy = minCy, maxCy do
    for cx = minCx, maxCx do
      local data = getChunkData(theme, cx, cy)
      local hazards = data and data.hazards
      if hazards then
        for i = 1, #hazards do
          local s = hazards[i]
          local f = s.foot
          if f then
            if f.shape == "circle" then
              local dx, dy = x - f.x, y - f.y
              local minD = effR + f.r
              local d2 = dx * dx + dy * dy
              if d2 <= minD * minD then
                local d = math_sqrt(d2)
                if d > 1e-4 then
                  return s, dx / d, dy / d
                else
                  return s, 1, 0
                end
              end
            elseif pointHitsShape(f, x, y, effR) then
              local cxH = (f.minX + f.maxX) * 0.5
              local cyH = (f.minY + f.maxY) * 0.5
              local dx, dy = x - cxH, y - cyH
              local d = math_sqrt(dx * dx + dy * dy)
              if d > 1e-4 then
                return s, dx / d, dy / d
              else
                return s, 1, 0
              end
            end
          end
        end
      end
    end
  end
  return nil, 0, 0
end

function M.resolveCircle(theme, x, y, radius, vx, vy)
  if type(x) ~= "number" or type(y) ~= "number" or x ~= x or y ~= y then
    return x or 0, y or 0, false, vx, vy, nil, nil
  end
  if not M.isThemeEnabled(theme) then
    return x, y, false, vx, vy, nil, nil
  end
  local r = radius or 14
  local collided = false
  local hitMat = nil
  local hitHazard = nil
  local curX, curY = x, y
  local curVx, curVy = vx, vy

  for _ = 1, 3 do
    local moved = false
    local minCx = math_floor((curX - r - 2) / CHUNK)
    local maxCx = math_floor((curX + r + 2) / CHUNK)
    local minCy = math_floor((curY - r - 2) / CHUNK)
    local maxCy = math_floor((curY + r + 2) / CHUNK)
    for cy = minCy, maxCy do
      for cx = minCx, maxCx do
        local data = getChunkData(theme, cx, cy)
        if data then
          local obs = data.obs
          for i = 1, #obs do
            local s = obs[i]
            local f = s.foot
            if f and curX + r > f.minX and curX - r < f.maxX and curY + r > f.minY and curY - r < f.maxY then
              local nxPos, nyPos, hit, normX, normY = pushCircleOutOfShape(f, curX, curY, r)
              if hit then
                curX, curY = nxPos, nyPos
                collided = true
                moved = true
                hitMat = s.material
                if s.isHazard then hitHazard = s end
                if curVx and curVy then
                  local dot = curVx * normX + curVy * normY
                  if dot < 0 then
                    curVx = curVx - dot * normX
                    curVy = curVy - dot * normY
                  end
                end
              end
            end
          end
        end
      end
    end
    if not moved then break end
  end

  return curX, curY, collided, curVx, curVy, hitMat, hitHazard
end

function M.testBulletHit(theme, x, y, prevX, prevY, radius)
  if not M.isThemeEnabled(theme) then
    return false, x, y, nil, 0, -1
  end
  local r = radius or 4
  local x0 = prevX or x
  local y0 = prevY or y
  local minX = math_min(x0, x) - r
  local maxX = math_max(x0, x) + r
  local minY = math_min(y0, y) - r
  local maxY = math_max(y0, y) + r
  local minCx = math_floor(minX / CHUNK)
  local maxCx = math_floor(maxX / CHUNK)
  local minCy = math_floor(minY / CHUNK)
  local maxCy = math_floor(maxY / CHUNK)

  local bestT, bestX, bestY, bestMat, bestNx, bestNy = nil, x, y, nil, 0, -1
  for cy = minCy, maxCy do
    for cx = minCx, maxCx do
      local data = getChunkData(theme, cx, cy)
      if data then
        local bodies = data.bodies
        for i = 1, #bodies do
          local s = bodies[i]
          local b = s.body
          if b and maxX >= b.minX and minX <= b.maxX and maxY >= b.minY and minY <= b.maxY then
            local t, hx, hy, nx, ny = segmentVsShape(b, x0, y0, x, y, r)
            if t and (not bestT or t < bestT) then
              bestT, bestX, bestY, bestMat, bestNx, bestNy = t, hx, hy, s.material, nx, ny
            end
          end
        end
      end
    end
  end
  if bestT ~= nil then
    return true, bestX, bestY, bestMat, bestNx, bestNy
  end
  return false, x, y, nil, 0, -1
end

function M.hasLineOfSight(theme, x1, y1, x2, y2)
  if not M.isThemeEnabled(theme) then return true end
  local hit = M.testBulletHit(theme, x2, y2, x1, y1, 2)
  return not hit
end

local function isPointBlocked(theme, x, y, r, ignoreHazards)
  local minCx = math_floor((x - r) / CHUNK)
  local maxCx = math_floor((x + r) / CHUNK)
  local minCy = math_floor((y - r) / CHUNK)
  local maxCy = math_floor((y + r) / CHUNK)
  for cy = minCy, maxCy do
    for cx = minCx, maxCx do
      local data = getChunkData(theme, cx, cy)
      if data then
        local obs = data.obs
        for i = 1, #obs do
          local s = obs[i]
          if not (ignoreHazards and s.isHazard) then
            local f = s.foot
            if f and pointHitsShape(f, x, y, r) then
              return true
            end
          end
        end
      end
    end
  end
  return false
end

function M.getSteeringAvoidance(theme, x, y, dirX, dirY, radius, lookAhead, biasSign)
  if not M.isThemeEnabled(theme) then
    return 0, 0, false
  end
  local r = (radius or 14) + 3
  local la = lookAhead or (36 + (radius or 14))
  local baseAng = math_atan2(dirY, dirX)
  local aheadX = x + dirX * la
  local aheadY = y + dirY * la
  local midX = x + dirX * (la * 0.55)
  local midY = y + dirY * (la * 0.55)

  if not isPointBlocked(theme, midX, midY, r, true) and not isPointBlocked(theme, aheadX, aheadY, r, true) then
    return 0, 0, false
  end

  local whiskerAng = 0.66 -- ~38 deg
  local rightAng = baseAng + whiskerAng
  local leftAng = baseAng - whiskerAng
  local rightBlocked = isPointBlocked(theme, x + math_cos(rightAng) * la * 0.9, y + math_sin(rightAng) * la * 0.9, r, true)
  local leftBlocked = isPointBlocked(theme, x + math_cos(leftAng) * la * 0.9, y + math_sin(leftAng) * la * 0.9, r, true)

  local side
  if leftBlocked and not rightBlocked then
    side = 1
  elseif rightBlocked and not leftBlocked then
    side = -1
  else
    side = (biasSign and biasSign ~= 0) and (biasSign > 0 and 1 or -1) or 1
  end

  local avoidMag = (leftBlocked and rightBlocked) and 1.18 or 0.86
  return side * avoidMag, side, true
end

function M.findClearPosition(theme, x, y, radius)
  if type(x) ~= "number" or type(y) ~= "number" or x ~= x or y ~= y then
    return x or 0, y or 0
  end
  if not M.isThemeEnabled(theme) then
    return x, y
  end
  local r = radius or 14
  local rx, ry, hit = M.resolveCircle(theme, x, y, r)
  if not hit then
    return x, y
  end
  local _, _, stillHit = M.resolveCircle(theme, rx, ry, r)
  if not stillHit then
    return rx, ry
  end
  local radii = { 24, 48, 72, 104, 140 }
  for ri = 1, #radii do
    local d = radii[ri]
    for k = 0, 7 do
      local ang = k * (math.pi * 0.25)
      local tx = x + math_cos(ang) * d
      local ty = y + math_sin(ang) * d
      if not isPointBlocked(theme, tx, ty, r + 2) then
        return tx, ty
      end
    end
  end
  return rx, ry
end

return M
