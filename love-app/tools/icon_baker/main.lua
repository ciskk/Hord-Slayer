-- Hord Slayer app icon baker.
-- Draws the real Kragdor model (src/render/heroes/kragdor.lua) over a moonlit
-- night sky and exports every icon layer used by packaging/generate_icons.ps1.
-- Run through tools/icon_baker/bake_icon.ps1 (stages src/ + assets/data next to
-- this file so the hero renderer and its shaders resolve normally).

local vg, heroes
local silShader

local SIL_SRC = [[
extern vec4 tint;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  float a = Texel(tex, tc).a;
  return vec4(tint.rgb, 1.0) * (tint.a * a);
}
]]

-- Variant framings (pixels relative to a 1024 canvas, scaled per output size).
local FULL = {
  heroScale = 31, heroX = 520, heroY = 818,
  moon = { 600, 300, 230 },
  mountains = true, embers = true, banner = true, noAxe = true
}
local ADAPTIVE = {
  heroScale = 15.5, heroX = 512, heroY = 660,
  moon = { 560, 400, 170 },
  mountains = true, embers = true, banner = false, noAxe = true
}
local SMALL = {
  heroScale = 36, heroX = 500, heroY = 880,
  moon = { 505, 300, 175 },
  mountains = false, embers = false, banner = false, noAxe = true
}

local function fillGrad(g)
  vg.setFillGradient(g)
end

local function clearGrad()
  vg.setFillGradient(nil)
end

-- Deterministic ember field (normalized coords, size, alpha)
local EMBERS = {
  { 0.08, 0.78, 0.010, 0.85 }, { 0.15, 0.64, 0.007, 0.60 }, { 0.22, 0.88, 0.012, 0.90 },
  { 0.11, 0.52, 0.005, 0.45 }, { 0.86, 0.70, 0.009, 0.80 }, { 0.93, 0.58, 0.006, 0.55 },
  { 0.80, 0.86, 0.011, 0.90 }, { 0.90, 0.92, 0.008, 0.70 }, { 0.70, 0.95, 0.006, 0.60 },
  { 0.30, 0.95, 0.007, 0.65 }, { 0.05, 0.40, 0.004, 0.35 }, { 0.95, 0.44, 0.005, 0.40 },
  { 0.18, 0.72, 0.004, 0.50 }, { 0.84, 0.50, 0.004, 0.40 }
}

local FAR_RIDGE = {
  { 0.00, 0.62 }, { 0.06, 0.55 }, { 0.10, 0.58 }, { 0.15, 0.47 }, { 0.19, 0.52 },
  { 0.24, 0.44 }, { 0.29, 0.53 }, { 0.36, 0.57 }, { 0.64, 0.58 }, { 0.70, 0.50 },
  { 0.74, 0.54 }, { 0.79, 0.41 }, { 0.83, 0.48 }, { 0.88, 0.38 }, { 0.92, 0.47 },
  { 0.96, 0.43 }, { 1.00, 0.50 }, { 1.00, 1.00 }, { 0.00, 1.00 }
}
local NEAR_RIDGE = {
  { 0.00, 0.74 }, { 0.05, 0.69 }, { 0.09, 0.72 }, { 0.13, 0.64 }, { 0.18, 0.71 },
  { 0.23, 0.76 }, { 0.30, 0.80 }, { 0.70, 0.80 }, { 0.77, 0.73 }, { 0.82, 0.66 },
  { 0.86, 0.70 }, { 0.91, 0.61 }, { 0.95, 0.68 }, { 1.00, 0.64 }, { 1.00, 1.00 },
  { 0.00, 1.00 }
}

local function ridge(pts, size, color)
  local out = {}
  for i = 1, #pts do
    out[i] = { pts[i][1] * size, pts[i][2] * size }
  end
  vg.setFillColor(color)
  vg.fillPolygon(out)
end

local function drawBackground(size, v)
  local k = size / 1024
  vg.reset()

  -- Night sky
  fillGrad(vg.linearGradient(0, 0, 0, size, {
    { 0.00, "#070b22" }, { 0.45, "#141d47" }, { 0.75, "#1a1838" }, { 1.00, "#08070d" }
  }))
  vg.fillRect(0, 0, size, size)
  clearGrad()

  -- Moon: one restrained glow + shaded disc + craters
  local mx, my, mr = v.moon[1] * k, v.moon[2] * k, v.moon[3] * k
  fillGrad(vg.radialGradient(mx, my, mr * 0.95, mx, my, mr * 1.55, {
    { 0.0, "rgba(176, 196, 255, 0.20)" }, { 1.0, "rgba(176, 196, 255, 0)" }
  }))
  vg.fillCircle(mx, my, mr * 1.55, 96)
  clearGrad()

  fillGrad(vg.radialGradient(mx - mr * 0.35, my - mr * 0.35, 0, mx, my, mr, {
    { 0.0, "#f6f3ea" }, { 0.6, "#dde3ee" }, { 1.0, "#a9b5cf" }
  }))
  vg.fillCircle(mx, my, mr, 128)
  clearGrad()

  vg.setFillColor("rgba(116, 132, 170, 0.22)")
  vg.fillCircle(mx - mr * 0.30, my - mr * 0.10, mr * 0.20, 48)
  vg.fillCircle(mx + mr * 0.35, my + mr * 0.30, mr * 0.13, 40)
  vg.fillCircle(mx + mr * 0.10, my - mr * 0.45, mr * 0.09, 32)
  vg.setFillColor("rgba(116, 132, 170, 0.14)")
  vg.fillCircle(mx - mr * 0.05, my + mr * 0.48, mr * 0.16, 40)

  -- Cloud bands crossing the lower moon
  vg.setFillColor("rgba(20, 28, 66, 0.78)")
  vg.fillEllipse(mx - mr * 0.6, my + mr * 0.72, mr * 1.1, mr * 0.10, 0, 48)
  vg.fillEllipse(mx + mr * 0.7, my + mr * 0.50, mr * 0.9, mr * 0.07, 0, 48)
  vg.setFillColor("rgba(20, 28, 66, 0.55)")
  vg.fillEllipse(mx + mr * 0.1, my + mr * 0.92, mr * 1.4, mr * 0.08, 0, 48)

  if v.mountains then
    ridge(FAR_RIDGE, size, "#131a3a")
    -- Ember glow from the valley floor
    fillGrad(vg.linearGradient(0, size * 0.62, 0, size, {
      { 0.0, "rgba(160, 40, 24, 0)" }, { 1.0, "rgba(160, 40, 24, 0.38)" }
    }))
    vg.fillRect(0, size * 0.62, size, size * 0.38)
    clearGrad()
    ridge(NEAR_RIDGE, size, "#0a0d1e")
  else
    fillGrad(vg.linearGradient(0, size * 0.70, 0, size, {
      { 0.0, "rgba(150, 36, 22, 0)" }, { 1.0, "rgba(150, 36, 22, 0.35)" }
    }))
    vg.fillRect(0, size * 0.70, size, size * 0.30)
    clearGrad()
  end

  if v.banner then
    -- Distant war banner on the left ridge
    local bx, by = size * 0.135, size * 0.40
    vg.setFillColor("#0d1022")
    vg.fillRect(bx - 4 * k, by, 8 * k, size * 0.26)
    vg.fillRect(bx - 22 * k, by + 16 * k, 44 * k, 6 * k)
    vg.setFillColor("#5b1519")
    vg.fillPolygon({
      { bx + 4 * k, by + 22 * k }, { bx + 64 * k, by + 22 * k }, { bx + 58 * k, by + 70 * k },
      { bx + 66 * k, by + 96 * k }, { bx + 46 * k, by + 86 * k }, { bx + 36 * k, by + 118 * k },
      { bx + 24 * k, by + 92 * k }, { bx + 4 * k, by + 104 * k }
    })
  end

  if v.embers then
    for i = 1, #EMBERS do
      local e = EMBERS[i]
      local ex, ey, er = e[1] * size, e[2] * size, e[3] * size
      vg.push()
      vg.translate(ex, ey)
      vg.rotate(0.785)
      vg.setFillColor({ 1, 0.48, 0.16, e[4] * 0.35 })
      vg.fillRect(-er * 1.8, -er * 1.8, er * 3.6, er * 3.6)
      vg.setFillColor({ 1, 0.62, 0.25, e[4] })
      vg.fillRect(-er, -er, er * 2, er * 2)
      vg.pop()
    end
  end
end

local function drawHero(size, v)
  local k = size / 1024
  vg.reset()
  heroes.renderHeroModel("BARBARIAN", {
    x = v.heroX * k,
    y = v.heroY * k,
    scale = v.heroScale * k,
    facing = 1,
    tFrame = 7, -- breath puff off, calm idle pose
    showShadow = false,
    showDorsalAxe = not v.noAxe
  })
end

local function newCanvas(size)
  return love.graphics.newCanvas(size, size, { msaa = 8 })
end

local function renderTo(canvas, fn)
  love.graphics.setCanvas({ canvas, stencil = true })
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setBlendMode("alpha")
  love.graphics.setColor(1, 1, 1, 1)
  fn()
  love.graphics.setCanvas()
end

-- Hero + moonlit rim (towards the moon) + soft contact shadow
local function drawHeroComposite(heroC, size)
  local k = size / 1024
  love.graphics.setBlendMode("alpha", "premultiplied")
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.setShader(silShader)
  silShader:send("tint", { 0.01, 0.01, 0.04, 0.55 })
  love.graphics.draw(heroC, -9 * k, 11 * k)
  silShader:send("tint", { 0.78, 0.85, 1.0, 0.95 })
  love.graphics.draw(heroC, 5 * k, -5 * k)
  love.graphics.setShader()
  love.graphics.draw(heroC, 0, 0)
  love.graphics.setBlendMode("alpha")
end

local function save(canvas, name)
  canvas:newImageData():encode("png", name)
  print("[icon_baker] wrote " .. name)
end

local function bakeRounded(size, v, name)
  local bgC, heroC, flat, out = newCanvas(size), newCanvas(size), newCanvas(size), newCanvas(size)
  renderTo(bgC, function() drawBackground(size, v) end)
  renderTo(heroC, function() drawHero(size, v) end)
  renderTo(flat, function()
    love.graphics.setBlendMode("alpha", "premultiplied")
    love.graphics.draw(bgC, 0, 0)
    drawHeroComposite(heroC, size)
  end)
  local radius = size * 0.19
  renderTo(out, function()
    love.graphics.stencil(function()
      love.graphics.rectangle("fill", 0, 0, size, size, radius, radius, 96)
    end, "replace", 1)
    love.graphics.setStencilTest("greater", 0)
    love.graphics.setBlendMode("alpha", "premultiplied")
    love.graphics.draw(flat, 0, 0)
    love.graphics.setBlendMode("alpha")
    -- Thin inner edge so the tile separates from light desktops
    love.graphics.setColor(0, 0, 0, 0.45)
    love.graphics.setLineWidth(math.max(1, size * 0.006))
    love.graphics.rectangle("line", size * 0.003, size * 0.003, size * 0.994, size * 0.994, radius, radius, 96)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setStencilTest()
  end)
  save(out, name)
  return flat
end

local function bakeAdaptive(size)
  local bgC, heroC, fg = newCanvas(size), newCanvas(size), newCanvas(size)
  renderTo(bgC, function() drawBackground(size, ADAPTIVE) end)
  renderTo(heroC, function() drawHero(size, ADAPTIVE) end)
  renderTo(fg, function() drawHeroComposite(heroC, size) end)
  save(bgC, "app_icon_adaptive_bg.png")
  save(fg, "app_icon_adaptive_fg.png")

  -- QA previews of launcher masks (circle + squircle, 72/108 visible area)
  local function preview(name, shape)
    local p = newCanvas(size)
    renderTo(p, function()
      local vis = size * (72 / 108)
      local off = (size - vis) / 2
      love.graphics.stencil(function()
        if shape == "circle" then
          love.graphics.circle("fill", size / 2, size / 2, vis / 2, 128)
        else
          love.graphics.rectangle("fill", off, off, vis, vis, vis * 0.3, vis * 0.3, 96)
        end
      end, "replace", 1)
      love.graphics.setStencilTest("greater", 0)
      love.graphics.setBlendMode("alpha", "premultiplied")
      love.graphics.draw(bgC, 0, 0)
      love.graphics.draw(fg, 0, 0)
      love.graphics.setBlendMode("alpha")
      love.graphics.setStencilTest()
      -- Safe-zone guide (66dp)
      love.graphics.setColor(1, 0, 1, 0.5)
      love.graphics.circle("line", size / 2, size / 2, size * (33 / 108), 128)
      love.graphics.setColor(1, 1, 1, 1)
    end)
    save(p, name)
  end
  preview("qa_adaptive_circle.png", "circle")
  preview("qa_adaptive_squircle.png", "squircle")
end

function love.load()
  vg = require("src.render.vg")
  vg.init()
  heroes = require("src.render.heroes.index")
  silShader = love.graphics.newShader(SIL_SRC)

  bakeRounded(1024, FULL, "app_icon.png")
  bakeRounded(256, SMALL, "app_icon_small.png")
  bakeAdaptive(1024)

  print("[icon_baker] save dir: " .. love.filesystem.getSaveDirectory())
  love.event.quit(0)
end
