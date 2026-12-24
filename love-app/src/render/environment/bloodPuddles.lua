-- GPU-accelerated organic blood puddle pool & physical 10-second lifecycle renderer.
-- Bakes an 8-variant RGBA8 fluid atlas once via GLSL -> ImageData -> Image (survives Android context loss).
local vg = require("src.render.vg")

local math_min = math.min
local math_max = math.max
local math_random = math.random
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
local ATLAS_ROWS = 2
local TILE_SIZE = 128
local ATLAS_W = ATLAS_COLS * TILE_SIZE -- 512
local ATLAS_H = ATLAS_ROWS * TILE_SIZE -- 256
local VARIANT_COUNT = ATLAS_COLS * ATLAS_ROWS -- 8

local bloodSplats = {}
for i = 1, MAX_BLOOD_SPLATS do
  bloodSplats[i] = {
    x = 0,
    y = 0,
    rot = 0,
    baseScale = 24,
    variant = 1,
    shadeVar = 0.5,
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
local lastVariant = 0

local atlasImage = nil
local renderShader = nil
local variantQuads = {}
local tf = love.math.newTransform()
local tintScratch = { 0, 0, 0 }

function M.init(whiteImg)
  if atlasImage then
    atlasImage:release()
    atlasImage = nil
  end
  if renderShader then
    renderShader:release()
    renderShader = nil
  end

  renderShader = love.graphics.newShader("src/render/shaders/blood_puddle.glsl")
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
    local row = math.floor((i - 1) / ATLAS_COLS)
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

  local v = math_random(1, VARIANT_COUNT)
  if v == lastVariant then
    v = (v % VARIANT_COUNT) + 1
  end
  lastVariant = v

  local hasOpts = opts ~= nil
  local baseScale
  if hasOpts then
    local rad = opts.radius or 14
    if rad <= 10 then
      baseScale = 16 + math_random() * 6
    elseif rad <= 18 then
      baseScale = 22 + math_random() * 10
    else
      baseScale = 28 + math_random() * 10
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
    baseScale = 21 + math_random() * 11
  end

  local rot
  if hasOpts and opts.angle ~= nil then
    rot = opts.angle + (math_random() - 0.5) * 0.52
  else
    rot = math_random() * TAU
  end

  local jitter = hasOpts and (opts.jitter or 5) or 8
  b.x = (x or 0) + (math_random() - 0.5) * jitter
  b.y = (y or 0) + (math_random() - 0.5) * jitter
  b.rot = rot
  b.baseScale = baseScale
  b.variant = v
  b.shadeVar = math_random()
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
  local left = cam.x - 96
  local right = cam.x + cam.camViewW + 96
  local top = cam.y - 96
  local bottom = cam.y + cam.camViewH + 96
  local aMul = alphaMul or 1.0

  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setShader(renderShader)
  renderShader:send("u_useTint", 0)

  local tintActive = false
  local halfTile = TILE_SIZE * 0.5
  local fadeSpan = math_max(0.001, MAX_BLOOD_LIFE - FADE_START)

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
        local rotNorm = ((b.rot % TAU) + TAU) % TAU / TAU
        local s = (b.baseScale * growScale) / halfTile

        tf:reset()
        tf:translate(b.x, b.y)
        tf:scale(1, GROUND_Y_SQUASH)
        tf:rotate(b.rot)
        tf:scale(s, s)
        tf:translate(-halfTile, -halfTile)

        if b.hasCustomColor then
          tintScratch[1], tintScratch[2], tintScratch[3] = b.cr, b.cg, b.cb
          renderShader:send("u_useTint", 1)
          renderShader:send("u_tintColor", tintScratch)
          tintActive = true
        elseif tintActive then
          renderShader:send("u_useTint", 0)
          tintActive = false
        end

        love.graphics.setColor(dryness, b.shadeVar, rotNorm, effFade)
        love.graphics.draw(atlasImage, variantQuads[b.variant], tf)
      end
    end
  end

  if tintActive then
    renderShader:send("u_useTint", 0)
  end
  love.graphics.setShader()
  love.graphics.setColor(1, 1, 1, 1)
end

return M
