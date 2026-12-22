-- Preloaded UI & Card icon atlases (ui_icons.png 64x64 cells, card_icons.png 192x192 cells)
local json = require("src.core.json")

local M = {}

local uiImg, uiQuads, uiCellW = nil, {}, 64
local cardImg, cardQuads, cardCellW = nil, {}, 96
local initialized = false

local KEY_ALIAS = {
  power = "damage",
  gold = "soul_coin",
  souls = "soul_coin",
  xp = "xp_tome",
  reroll = "dice",
  speed = "boot",
  hp = "heart",
  frost_passive = "frost",
  haste = "cooldown",
  SWORD = "sword",
  AXE = "axe",
  STAFF = "staff",
  HAMMER = "hammer",
  POTION = "potion",
  ORBITALS = "orbitals",
  AURA = "aura",
}

function M.init()
  if initialized then return M end
  initialized = true

  if love.filesystem.getInfo("assets/images/ui_icons.png") and love.filesystem.getInfo("assets/images/ui_icons.json") then
    uiImg = love.graphics.newImage("assets/images/ui_icons.png")
    uiImg:setFilter("linear", "linear")
    local meta = json.decode(love.filesystem.read("assets/images/ui_icons.json"))
    uiCellW = meta.cellW or 64
    local iw, ih = uiImg:getDimensions()
    for name, f in pairs(meta.frames or {}) do
      uiQuads[name] = love.graphics.newQuad(f.x, f.y, f.w, f.h, iw, ih)
    end
  end

  if love.filesystem.getInfo("assets/images/card_icons.png") and love.filesystem.getInfo("assets/images/card_icons.json") then
    local okMip, imgMip = pcall(love.graphics.newImage, "assets/images/card_icons.png", { mipmaps = true })
    if okMip and imgMip then
      cardImg = imgMip
      pcall(function() cardImg:setMipmapFilter("linear", 0) end)
    else
      cardImg = love.graphics.newImage("assets/images/card_icons.png")
    end
    cardImg:setFilter("linear", "linear")
    local meta = json.decode(love.filesystem.read("assets/images/card_icons.json"))
    cardCellW = meta.cellW or 192
    local iw, ih = cardImg:getDimensions()
    for name, f in pairs(meta.frames or {}) do
      cardQuads[name] = love.graphics.newQuad(f.x, f.y, f.w, f.h, iw, ih)
    end
  end

  return M
end

local function resolveUiKey(key)
  if not key then return nil end
  if uiQuads[key] then return key end
  local alias = KEY_ALIAS[key]
  if alias and uiQuads[alias] then return alias end
  local low = tostring(key):lower()
  if uiQuads[low] then return low end
  return nil
end

local function resolveCardKey(key)
  if not key then return nil end
  if cardQuads[key] then return key end
  local low = tostring(key):lower()
  if cardQuads[low] then return low end
  return nil
end

function M.hasUi(key)
  return resolveUiKey(key) ~= nil
end

function M.hasCard(key)
  return resolveCardKey(key) ~= nil
end

local function drawFallbackDiamond(cx, cy, size, r, g, b, a)
  local half = (size or 20) * 0.42
  love.graphics.setColor(r or 1, g or 0.84, b or 0.35, a or 1)
  love.graphics.polygon("line", cx, cy - half, cx + half, cy, cx, cy + half, cx - half, cy)
  love.graphics.setColor(r or 1, g or 0.84, b or 0.35, (a or 1) * 0.35)
  love.graphics.polygon("fill", cx, cy - half * 0.7, cx + half * 0.7, cy, cx, cy + half * 0.7, cx - half * 0.7, cy)
end

function M.drawUi(key, cx, cy, size, r, g, b, a)
  if not initialized then M.init() end
  local rk = resolveUiKey(key)
  if rk and uiImg and uiQuads[rk] then
    local sc = (size or 24) / uiCellW
    love.graphics.setColor(r or 1, g or 1, b or 1, a or 1)
    love.graphics.draw(uiImg, uiQuads[rk], cx, cy, 0, sc, sc, uiCellW * 0.5, uiCellW * 0.5)
    return true
  end
  drawFallbackDiamond(cx, cy, size, r, g, b, a)
  return false
end

function M.drawCard(key, cx, cy, size, r, g, b, a)
  if not initialized then M.init() end
  local ck = resolveCardKey(key)
  if ck and cardImg and cardQuads[ck] then
    local sc = (size or 48) / cardCellW
    love.graphics.setColor(r or 1, g or 1, b or 1, a or 1)
    love.graphics.draw(cardImg, cardQuads[ck], cx, cy, 0, sc, sc, cardCellW * 0.5, cardCellW * 0.5)
    return true
  end
  return M.drawUi(key, cx, cy, size, r, g, b, a)
end

return M
