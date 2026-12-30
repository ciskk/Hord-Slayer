-- 1:1 port of src/render/minibosses/threatGlyph.js and src/render/enemies/enemyDecorators.js
-- Includes pre-rendered 24x24 status icons (poison skull, 3-layer flame, 6-arm barbed snowflake),
-- subtle miniboss threatGlyph, Cinzel floating HP/Cast bars, melee telegraphs, ground emergence,
-- leap reticle & landing splash, radial charge sector, kinematic squash/stretch, and elite crowns.

local vg = require("src.render.vg")
local theme = require("src.ui.theme")
local kragdorUlt = require("src.render.kragdorUlt")

local M = {}

local cos = math.cos
local sin = math.sin
local max = math.max
local min = math.min
local sqrt = math.sqrt
local atan2 = math.atan2
local PI = math.pi
local TAU = PI * 2

local STALKER_DASH_WINDUP = 30

local STATUS_COMBOS = {
  [0] = {},
  [1] = { "poison" },
  [2] = { "fire" },
  [3] = { "poison", "fire" },
  [4] = { "freeze" },
  [5] = { "poison", "freeze" },
  [6] = { "fire", "freeze" },
  [7] = { "poison", "fire", "freeze" },
}
M.STATUS_COMBOS = STATUS_COMBOS

local SNOWFLAKE_ARMS = {}
for k = 0, 5 do
  local ang = (k * PI) / 3
  local ca, sa = cos(ang), sin(ang)
  local bx, by = ca * 2.6, sa * 2.6
  SNOWFLAKE_ARMS[k + 1] = {
    x = ca * 4.6,
    y = sa * 4.6,
    bx = bx,
    by = by,
    barb1X = bx + cos(ang + PI * 0.25) * 1.6,
    barb1Y = by + sin(ang + PI * 0.25) * 1.6,
    barb2X = bx + cos(ang - PI * 0.25) * 1.6,
    barb2Y = by + sin(ang - PI * 0.25) * 1.6,
  }
end

local CHARGE_GRAD_STOPS = vg.compileStops({
  { 0.0,  { 1.0, 71 / 255, 87 / 255, 0.45 } },
  { 0.75, { 1.0, 71 / 255, 87 / 255, 0.18 } },
  { 1.0,  { 1.0, 71 / 255, 87 / 255, 0.0 } },
})

local UTF8_LOWER_TO_UPPER = {
  ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["ä"] = "Ä",
  ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["ë"] = "Ë",
  ["í"] = "Í", ["ì"] = "Ì", ["î"] = "Î", ["ï"] = "Ï",
  ["ó"] = "Ó", ["ò"] = "Ò", ["ô"] = "Ô", ["õ"] = "Õ", ["ö"] = "Ö",
  ["ú"] = "Ú", ["ù"] = "Ù", ["û"] = "Û", ["ü"] = "Ü",
  ["ç"] = "Ç", ["ñ"] = "Ñ",
}

local function utf8Upper(str)
  if type(str) ~= "string" then return "" end
  local out = str:gsub("[\192-\255][\128-\191]*", function(ch)
    return UTF8_LOWER_TO_UPPER[ch] or ch
  end)
  return out:upper()
end
M.utf8Upper = utf8Upper

local poisonCanvas, fireCanvas, snowflakeCanvas
local statusAtlasCanvas, statusIconBatch
local statusQuads = {}
local crownAtlasCanvas, crownBatch
local crownQuads = {}
local statusBatchActive = false
local initialized = false

local function renderPurpleSkullVector(cx, cy)
  vg.push()
  vg.translate(cx, cy)

  -- Dark circular backing with radiant purple ring
  vg.beginPath()
  vg.arc(0, 0, 7.5, 0, TAU, false, 28)
  vg.setFillColor("rgba(18, 10, 28, 0.92)")
  vg.fill()
  vg.setStrokeColor("#c084fc")
  vg.setLineWidth(1.3)
  vg.stroke()

  -- Cranium in vivid purple
  vg.setFillColor("#a855f7")
  vg.beginPath()
  vg.arc(0, -1.2, 4.2, PI * 0.95, PI * 0.05, false, 20)
  vg.lineTo(2.2, 2.2)
  vg.lineTo(1.6, 4.0)
  vg.lineTo(-1.6, 4.0)
  vg.lineTo(-2.2, 2.2)
  vg.closePath()
  vg.fill()

  -- Forehead specular glint
  vg.setFillColor("#e9d5ff")
  vg.fillCircle(-1.2, -3.0, 1.2, 12)

  -- Dark tilted eye sockets
  vg.setFillColor("#1e0538")
  vg.fillEllipse(-1.5, -0.6, 1.1, 1.4, -0.15, 14)
  vg.fillEllipse(1.5, -0.6, 1.1, 1.4, 0.15, 14)

  -- Nasal cavity
  vg.beginPath()
  vg.moveTo(0, 1.2)
  vg.lineTo(-0.6, 2.0)
  vg.lineTo(0.6, 2.0)
  vg.closePath()
  vg.fill()

  -- Jaw teeth lines
  vg.setStrokeColor("#1e0538")
  vg.setLineWidth(0.8)
  vg.beginPath()
  vg.moveTo(-0.7, 2.8); vg.lineTo(-0.7, 4.0)
  vg.moveTo(0.7, 2.8);  vg.lineTo(0.7, 4.0)
  vg.stroke()

  vg.pop()
end

local function renderFireVector(cx, cy)
  vg.push()
  vg.translate(cx, cy)

  -- Dark circular backing with orange flame ring
  vg.beginPath()
  vg.arc(0, 0, 7.5, 0, TAU, false, 28)
  vg.setFillColor("rgba(28, 12, 6, 0.92)")
  vg.fill()
  vg.setStrokeColor("#ff793f")
  vg.setLineWidth(1.3)
  vg.stroke()

  -- Outer flame (Red-Orange)
  vg.setFillColor("#ff4757")
  vg.beginPath()
  vg.moveTo(0, 4.8)
  vg.bezierCurveTo(-4.2, 4.2, -4.6, 0.5, -2.5, -1.8, 10)
  vg.bezierCurveTo(-2.8, -0.2, -2.0, 0.4, -1.2, -0.5, 8)
  vg.bezierCurveTo(-1.8, -2.6, -0.5, -4.5, 0, -5.5, 10)
  vg.bezierCurveTo(0.6, -4.0, 1.8, -2.4, 1.5, -0.4, 10)
  vg.bezierCurveTo(2.4, 0.6, 3.2, -0.2, 2.8, -1.6, 8)
  vg.bezierCurveTo(4.6, 0.5, 4.2, 4.2, 0, 4.8, 10)
  vg.closePath()
  vg.fill()

  -- Mid flame (Golden Orange)
  vg.setFillColor("#ffa502")
  vg.beginPath()
  vg.moveTo(0, 4.2)
  vg.bezierCurveTo(-2.8, 3.8, -3.0, 1.2, -1.5, -0.5, 10)
  vg.bezierCurveTo(-0.8, -2.0, 0.2, -3.2, 0, -4.0, 8)
  vg.bezierCurveTo(0.8, -2.6, 1.8, -1.2, 1.5, -0.5, 8)
  vg.bezierCurveTo(3.0, 1.2, 2.8, 3.8, 0, 4.2, 10)
  vg.closePath()
  vg.fill()

  -- Incandescent inner core (Yellow / White)
  vg.setFillColor("#ffeaa7")
  vg.beginPath()
  vg.moveTo(0, 3.6)
  vg.bezierCurveTo(-1.6, 3.4, -1.8, 1.6, -0.6, 0.2, 8)
  vg.bezierCurveTo(0, -1.0, 0.3, -1.8, 0, -2.2, 8)
  vg.bezierCurveTo(0.5, -1.4, 1.2, 0.2, 0.6, 0.2, 8)
  vg.bezierCurveTo(1.8, 1.6, 1.6, 3.4, 0, 3.6, 8)
  vg.closePath()
  vg.fill()

  vg.pop()
end

local function renderSnowflakeVector(cx, cy)
  vg.push()
  vg.translate(cx, cy)

  -- Dark circular backing with ice blue ring
  vg.beginPath()
  vg.arc(0, 0, 7.5, 0, TAU, false, 28)
  vg.setFillColor("rgba(6, 18, 30, 0.92)")
  vg.fill()
  vg.setStrokeColor("#74b9ff")
  vg.setLineWidth(1.3)
  vg.stroke()

  -- 6-arm barbed radial snowflake
  vg.setLineCap("round")
  vg.setStrokeColor("#e3f4ff")
  vg.setLineWidth(1.2)
  vg.beginPath()
  for k = 1, 6 do
    local arm = SNOWFLAKE_ARMS[k]
    vg.moveTo(0, 0); vg.lineTo(arm.x, arm.y)
    vg.moveTo(arm.bx, arm.by); vg.lineTo(arm.barb1X, arm.barb1Y)
    vg.moveTo(arm.bx, arm.by); vg.lineTo(arm.barb2X, arm.barb2Y)
  end
  vg.stroke()

  -- Central diamond crystal
  vg.setFillColor("#74b9ff")
  vg.beginPath()
  vg.moveTo(0, -1.8)
  vg.lineTo(1.8, 0)
  vg.lineTo(0, 1.8)
  vg.lineTo(-1.8, 0)
  vg.closePath()
  vg.fill()

  -- Bright white center glint
  vg.setFillColor("#ffffff")
  vg.fillCircle(0, 0, 0.8, 10)

  vg.pop()
end

function M.init()
  if initialized then return end
  vg.init()
  local lg = love.graphics
  local prevCanvas = lg.getCanvas()
  local size = 24

  local function bakeIcon(drawFn)
    local c = lg.newCanvas(size, size, { dpiscale = 1 })
    c:setFilter("linear", "linear")
    lg.setCanvas(c)
    lg.clear(0, 0, 0, 0)
    lg.push("all")
    lg.origin()
    vg.reset()
    drawFn(12, 12)
    vg.reset()
    lg.pop()
    return c
  end

  poisonCanvas = bakeIcon(renderPurpleSkullVector)
  fireCanvas = bakeIcon(renderFireVector)
  snowflakeCanvas = bakeIcon(renderSnowflakeVector)

  -- Unified 72x24 status icon atlas + SpriteBatch (1 GPU draw call for all active mob icons)
  statusAtlasCanvas = lg.newCanvas(72, 24, { msaa = 0, dpiscale = 1 })
  statusAtlasCanvas:setFilter("linear", "linear")
  lg.push("all")
  lg.origin()
  lg.setScissor()
  lg.setShader()
  lg.setCanvas(statusAtlasCanvas)
  lg.clear(0, 0, 0, 0)
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(1, 1, 1, 1)
  lg.draw(poisonCanvas, 0, 0)
  lg.draw(fireCanvas, 24, 0)
  lg.draw(snowflakeCanvas, 48, 0)
  lg.pop()

  statusQuads.poison = lg.newQuad(0, 0, 24, 24, 72, 24)
  statusQuads.fire = lg.newQuad(24, 0, 24, 24, 72, 24)
  statusQuads.freeze = lg.newQuad(48, 0, 24, 24, 72, 24)
  statusIconBatch = lg.newSpriteBatch(statusAtlasCanvas, 256, "stream")

  -- Unified 64x16 (2x HiDPI) elite crown atlas + SpriteBatch (1 GPU draw call for all elite crowns)
  crownAtlasCanvas = lg.newCanvas(64, 16, { msaa = 0, dpiscale = 2 })
  crownAtlasCanvas:setFilter("linear", "linear")
  lg.push("all")
  lg.origin()
  lg.setScissor()
  lg.setShader()
  lg.setCanvas(crownAtlasCanvas)
  lg.clear(0, 0, 0, 0)
  lg.setBlendMode("alpha", "alphamultiply")
  local crownDefs = {
    { key = "HASTE",   x = 8,  r = 234 / 255, g = 208 / 255, b = 125 / 255 },
    { key = "TOXIC",   x = 24, r = 133 / 255, g = 201 / 255, b = 128 / 255 },
    { key = "FROST",   x = 40, r = 149 / 255, g = 212 / 255, b = 232 / 255 },
    { key = "DEFAULT", x = 56, r = 128 / 255, g = 200 / 255, b = 191 / 255 },
  }
  local ccy = 9
  for _, cd in ipairs(crownDefs) do
    local ccx = cd.x
    lg.setColor(cd.r, cd.g, cd.b, 1)
    lg.polygon("fill",
      ccx - 6, ccy + 3, ccx - 7, ccy - 3, ccx - 2, ccy,
      ccx,     ccy - 5, ccx + 2, ccy,     ccx + 7, ccy - 3, ccx + 6, ccy + 3)
    lg.setColor(17 / 255, 21 / 255, 27 / 255, 1)
    lg.setLineWidth(1.3)
    lg.polygon("line",
      ccx - 6, ccy + 3, ccx - 7, ccy - 3, ccx - 2, ccy,
      ccx,     ccy - 5, ccx + 2, ccy,     ccx + 7, ccy - 3, ccx + 6, ccy + 3)
  end
  lg.setLineWidth(1)
  lg.pop()

  crownQuads.HASTE   = lg.newQuad(0,  0, 16, 16, 64, 16)
  crownQuads.TOXIC   = lg.newQuad(16, 0, 16, 16, 64, 16)
  crownQuads.FROST   = lg.newQuad(32, 0, 16, 16, 64, 16)
  crownQuads.DEFAULT = lg.newQuad(48, 0, 16, 16, 64, 16)
  crownBatch = lg.newSpriteBatch(crownAtlasCanvas, 128, "stream")

  statusBatchActive = false

  lg.setCanvas(prevCanvas)
  lg.setColor(1, 1, 1, 1)
  initialized = true
end

function M.getStatusIconCanvases()
  if not initialized then M.init() end
  return poisonCanvas, fireCanvas, snowflakeCanvas
end

function M.getStatusAtlasAndBatch()
  if not initialized then M.init() end
  return statusAtlasCanvas, statusIconBatch, statusQuads
end

function M.beginStatusBatch()
  if not initialized then M.init() end
  statusIconBatch:clear()
  if crownBatch then crownBatch:clear() end
  statusBatchActive = true
end

function M.flushStatusBatch()
  if not initialized then return end
  statusBatchActive = false
  local lg = love.graphics
  local hasCrowns = crownBatch and crownBatch:getCount() > 0
  local hasIcons = statusIconBatch and statusIconBatch:getCount() > 0
  if hasCrowns or hasIcons then
    local prevBlend, prevAlpha = lg.getBlendMode()
    lg.setShader()
    lg.setBlendMode("alpha", "premultiplied")
    lg.setColor(1, 1, 1, 1)
    if hasCrowns then
      lg.draw(crownBatch)
      crownBatch:clear()
    end
    if hasIcons then
      lg.draw(statusIconBatch)
      statusIconBatch:clear()
    end
    lg.setBlendMode(prevBlend, prevAlpha)
  end
end

-- Exact 1:1 port of src/render/minibosses/threatGlyph.js
function M.drawThreatGlyph(x, y, R, isEnraged, alphaMul)
  local lg = love.graphics
  local aMul = alphaMul or 1.0
  local alpha = (isEnraged and 0.7 or 0.38) * aMul
  if alpha <= 0.001 then return end
  if isEnraged then
    lg.setColor(215 / 255, 120 / 255, 103 / 255, alpha) -- #d77867
    lg.setLineWidth(1.8)
  else
    lg.setColor(174 / 255, 149 / 255, 98 / 255, alpha)  -- #ae9562
    lg.setLineWidth(1.2)
  end
  lg.ellipse("line", x, y + R * 0.88, R * 1.1, R * 0.3, 32)
  lg.setLineWidth(1)
end

function M.drawDyingThreatGlyph(x, y, R, t, alphaMul)
  local alpha = max(0, 1 - t * 2.5) * (alphaMul or 1.0)
  if alpha <= 0.001 then return end
  M.drawThreatGlyph(x, y, R, false, alpha)
end

-- Inline crisp vector emblems replacing Unicode ★ / ⚡ so Cinzel-Bold never shows missing glyphs
local function drawInlineStar(cx, cy, outerR, innerR)
  local pts = {}
  for k = 0, 9 do
    local a = -PI * 0.5 + k * (PI / 5)
    local r = (k % 2 == 0) and outerR or innerR
    pts[#pts + 1] = cx + cos(a) * r
    pts[#pts + 1] = cy + sin(a) * r
  end
  love.graphics.polygon("fill", pts)
end

local function drawInlineBolt(cx, cy, h)
  local s = h * 0.5
  love.graphics.polygon("fill",
    cx + s * 0.25, cy - s,
    cx - s * 0.65, cy + s * 0.08,
    cx - s * 0.05, cy + s * 0.08,
    cx - s * 0.28, cy + s,
    cx + s * 0.68, cy - s * 0.14,
    cx + s * 0.08, cy - s * 0.14)
end

-- Exact 1:1 port of enemyDecorators.js:drawMiniBossHpOverlay
function M.drawMiniBossHpOverlay(e, mobAlpha)
  local lg = love.graphics
  local aMul = mobAlpha or 1.0
  local er = e.radius or 24
  local barW = 64
  local barH = 6
  local hpPct = max(0, min(1, (e.hp or 0) / max(1, e.maxHp or e.hp or 1)))
  local offsetY = e.y - er * 1.5 - 16
  local enraged = not not e.enraged

  -- 1. Stylized golden/crimson Cinzel name
  local rawName = (e.name and e.name ~= "") and e.name or (e.baseType or "MINIBOSS")
  local label = utf8Upper(rawName)
  local fnt = theme.font("cinzel", 18, 700)
  local prevFont = lg.getFont()
  lg.setFont(fnt)
  local textScale = 0.5 -- crisp 9px world height
  local textW = fnt:getWidth(label) * textScale
  local textH = fnt:getHeight() * textScale
  local iconW = 7
  local gap = 3
  local totalW = iconW + gap + textW
  local startX = e.x - totalW * 0.5
  local textY = offsetY - 3 - textH
  local iconCy = offsetY - 3 - textH * 0.5

  -- Drop shadow (offset +1px Y)
  lg.setColor(0, 0, 0, 0.9 * aMul)
  if enraged then
    drawInlineBolt(startX + iconW * 0.5, iconCy + 1, 7.5)
  else
    drawInlineStar(startX + iconW * 0.5, iconCy + 1, 3.6, 1.6)
  end
  lg.print(label, startX + iconW + gap, textY + 1, 0, textScale, textScale)

  -- Foreground
  if enraged then
    lg.setColor(1.0, 71 / 255, 87 / 255, aMul) -- #ff4757
    drawInlineBolt(startX + iconW * 0.5, iconCy, 7.5)
  else
    lg.setColor(241 / 255, 196 / 255, 15 / 255, aMul) -- #f1c40f
    drawInlineStar(startX + iconW * 0.5, iconCy, 3.6, 1.6)
  end
  lg.print(label, startX + iconW + gap, textY, 0, textScale, textScale)
  if prevFont then lg.setFont(prevFont) end

  -- 2. Elite HP Bar background, fill & metallic border
  local bx = e.x - barW * 0.5
  lg.setColor(10 / 255, 12 / 255, 16 / 255, 0.9 * aMul)
  lg.rectangle("fill", bx, offsetY, barW, barH)

  if enraged then
    lg.setColor(231 / 255, 76 / 255, 60 / 255, aMul) -- #e74c3c
  elseif e.isStoneForm then
    lg.setColor(149 / 255, 165 / 255, 166 / 255, aMul) -- #95a5a6
  else
    lg.setColor(243 / 255, 156 / 255, 18 / 255, aMul) -- #f39c12
  end
  lg.rectangle("fill", bx, offsetY, barW * hpPct, barH)

  if enraged then
    lg.setColor(1.0, 107 / 255, 129 / 255, aMul) -- #ff6b81
  else
    lg.setColor(241 / 255, 196 / 255, 15 / 255, aMul) -- #f1c40f
  end
  lg.setLineWidth(1.2)
  lg.rectangle("line", bx, offsetY, barW, barH)

  -- 3. Real-time cyan Cast Bar during WINDUP
  if e.actionState == "WINDUP" and e.castProgress ~= nil then
    local castW = barW - 6
    local castH = 3.5
    local castX = e.x - castW * 0.5
    local castY = offsetY + barH + 3
    local prog = max(0, min(1, e.castProgress))

    lg.setColor(15 / 255, 15 / 255, 20 / 255, 0.85 * aMul)
    lg.rectangle("fill", castX, castY, castW, castH)
    lg.setColor(0, 206 / 255, 201 / 255, aMul) -- #00cec9
    lg.rectangle("fill", castX, castY, castW * prog, castH)
    lg.setColor(129 / 255, 236 / 255, 236 / 255, aMul) -- #81ecec
    lg.setLineWidth(0.8)
    lg.rectangle("line", castX, castY, castW, castH)
  end

  lg.setLineWidth(1)
end

local function computeWindupProgress(e)
  local maxF = (e.attackWindupFrames and e.attackWindupFrames > 0) and e.attackWindupFrames
    or ((e.windupDuration and e.windupDuration > 0) and e.windupDuration or 20)
  local curT = max(0, (e.attackTimer ~= nil and e.attackTimer) or (e.stateTimer ~= nil and e.stateTimer) or 0)
  return min(1, max(0, 1 - (curT / maxF)))
end

local function computeDashAimProgress(e)
  if e.dashProgressOverride ~= nil then
    return min(1, max(0, e.dashProgressOverride))
  end
  local windMax = max(1, e.dashWindupMax or STALKER_DASH_WINDUP)
  return min(1, max(0, 1 - ((e.dashTimer or 0) / windMax)))
end

local function computeMeleeReach(e, player)
  local pr = (player and player.radius) or 14
  local er = e.radius or 12
  local ar = e.attackRange
  if ar == nil then
    return pr + er + 7
  elseif ar <= 24 then
    return pr + er + ar
  else
    return ar
  end
end

-- Exact 1:1 port of enemyDecorators.js:drawEnemyAttackTelegraph (world space)
-- Ranged / projectile / caster / subterranean mobs & ranged minibosses never show melee attack cones
local NO_CONE_TYPES = {
  SHOOTER = true,
  NECRO = true,
  TOLL_BELLRINGER = true,
  MIRROR_BANSHEE = true,
  SNIPER_CULTIST = true,
  PLAGUE_APOTHECARY = true,
  FORGE_PYREGUARD = true,
  RUNE_SCRIBE = true,
  STALKER = true,
  VAMPIRE_GARGOYLE = true,
  MAGMA_SLAG = true,
  CURSED_CHEST = true,
  ARTILLERY_MECH = true,
  SIEGE_CAPTAIN = true,
  FIRE_INCINERATOR = true,
  HIGH_OCCULTIST = true,
  RUNIC_WARDEN = true,
  BROOD_MATRIARCH = true,
  MOBILE_HIVE = true,
  VOID_PRECURSOR = true,
  QUANTUM_SLICER = true,
}

local NO_CONE_MINIBOSS_SKILLS = {
  BARRAGE = true,
  RADIAL = true,
  CHAOS_SPIRAL = true,
  VORTEX = true,
  EVENT_HORIZON = true,
  APOCALYPSE_SLAM = true,
  SUMMON = true,
  ORBS = true,
  BEAM = true,
  NOVA = true,
}

function M.drawEnemyAttackTelegraph(e, player, frameCount, mobAlpha, state)
  if not e or (e.stunTimer or 0) > 0 then return false end
  if player and ((player.invisTimer or 0) > 0 or player.isPhasing) and not e.isBoss then return false end
  if e.noMelee or e.isTargetable == false or NO_CONE_TYPES[e.baseType] then return false end
  if e.isMiniBoss and e.actionState == "WINDUP" and NO_CONE_MINIBOSS_SKILLS[e.currentSkill] then
    return false
  end

  -- Fast reject before computing atan2 / fallbacks (~99% of mobs in 500-mob swarms)
  local cs = e.combatState
  if cs ~= "WINDUP" and cs ~= "STRIKE"
    and e.lanceState ~= "aim"
    and (e.actionState ~= "WINDUP" or e.isBoss) then
    return false
  end

  local isAttacking = false
  local progress = 0
  local isStrike = false
  local attackAngle = 0
  local attackRange = 0
  local er = e.radius or 12
  local facing = e.facing or 1
  local fallbackAim = (player and atan2((player.y or 0) - e.y, (player.x or 0) - e.x)) or (facing == -1 and PI or 0)

  if e.combatState == "WINDUP" then
    isAttacking = true
    progress = computeWindupProgress(e)
    attackAngle = e.attackAngle or e.aimAngle or fallbackAim
    attackRange = computeMeleeReach(e, player)
  elseif e.combatState == "STRIKE" then
    isAttacking = true
    isStrike = true
    progress = 1.0
    attackAngle = e.attackAngle or e.aimAngle or fallbackAim
    attackRange = computeMeleeReach(e, player)
  elseif e.lanceState == "aim" then
    isAttacking = true
    progress = min(1, max(0, 1 - ((e.lanceTimer or 0) / 20)))
    attackAngle = e.lanceAngle or e.aimAngle or fallbackAim
    attackRange = 85
  elseif e.actionState == "WINDUP" and not e.isBoss then
    isAttacking = true
    if e.castProgress ~= nil then
      progress = min(1, max(0, e.castProgress))
    else
      local dur = max(1, e.actionMaxTimer or e.windupDuration or 20)
      local rem = (e.actionTimer ~= nil) and e.actionTimer or (e.stateTimer or 0)
      progress = min(1, max(0, 1 - (rem / dur)))
    end
    attackAngle = e.pounceAngle or e.windupAngle or e.aimAngle or fallbackAim
    attackRange = er * 2.4 + 25
  end

  if not isAttacking then return false end

  -- Strict effective-range proximity check: never emit a cone when player is out of reach
  if player then
    local pdx = (player.x or 0) - e.x
    local pdy = (player.y or 0) - e.y
    local distSq = pdx * pdx + pdy * pdy
    local maxShowR
    if e.isMiniBoss and e.actionState == "WINDUP" then
      maxShowR = max(attackRange + 85, 255)
    else
      maxShowR = attackRange + (player.radius or 14) + 55
    end
    if distSq > maxShowR * maxShowR then
      return false
    end
  end

  if state then
    local isPriority = e.isBoss or e.isMiniBoss or e.isElite
    if not isPriority then
      if (state.count or 0) >= (state.max or 6) then
        return false
      end
      state.count = (state.count or 0) + 1
    end
  end

  local lg = love.graphics
  local aMul = mobAlpha or 1.0
  local arcHalf = PI * 0.42
  local startAng = attackAngle - arcHalf
  local endAng = attackAngle + arcHalf
  local maxR = max(er + 10, attackRange)
  local ex, ey = e.x, e.y

  -- 1A. Translucent red danger cone background
  lg.setColor(231 / 255, 76 / 255, 60 / 255, 0.08 * aMul)
  lg.arc("fill", "pie", ex, ey, maxR, startAng, endAng, 24)

  -- Outer delimiter arc + side boundary radii
  lg.setColor(1.0, 71 / 255, 87 / 255, 0.38 * aMul)
  lg.setLineWidth(1.3)
  lg.arc("line", "open", ex, ey, maxR, startAng, endAng, 24)
  lg.line(ex, ey, ex + cos(startAng) * maxR, ey + sin(startAng) * maxR)
  lg.line(ex, ey, ex + cos(endAng) * maxR, ey + sin(endAng) * maxR)

  -- 1B. Advancing crimson fill or STRIKE flash
  local currentR = max(er * 0.6, maxR * max(0.06, progress))
  if not isStrike then
    lg.setColor(231 / 255, 76 / 255, 60 / 255, (0.18 + progress * 0.36) * aMul)
    lg.arc("fill", "pie", ex, ey, currentR, startAng, endAng, 24)

    local isImminent = progress > 0.82
    if isImminent then
      lg.setColor(1, 1, 1, aMul)
      lg.setLineWidth(3.0)
    else
      lg.setColor(1.0, 71 / 255, 87 / 255, aMul)
      lg.setLineWidth(2.2)
    end
    lg.arc("line", "open", ex, ey, currentR, startAng, endAng, 24)

    if isImminent then
      lg.setColor(1, 1, 1, 0.85 * aMul)
      lg.setLineWidth(1.3)
      lg.arc("line", "open", ex, ey, currentR * 0.94, startAng, endAng, 24)
    end
  else
    -- STRIKE flash (3.6px crisp white outer slash arc)
    lg.setColor(1.0, 71 / 255, 87 / 255, 0.58 * aMul)
    lg.arc("fill", "pie", ex, ey, maxR, startAng, endAng, 24)
    lg.setColor(1, 1, 1, aMul)
    lg.setLineWidth(3.6)
    lg.arc("line", "open", ex, ey, maxR, startAng, endAng, 24)
  end

  -- 2. 360-degree radial charge ring at enemy base
  local ringR = max(10, er + 4)
  local startRingAng = -PI * 0.5
  local sweepAng = progress * TAU

  lg.setColor(1.0, 71 / 255, 87 / 255, 0.25 * aMul)
  lg.setLineWidth(1.8)
  lg.circle("line", ex, ey, ringR, 28)

  if sweepAng > 0 then
    local isRingFull = progress > 0.82
    if isRingFull then
      lg.setColor(1, 1, 1, aMul)
      lg.setLineWidth(2.6)
    else
      lg.setColor(1.0, 71 / 255, 87 / 255, aMul)
      lg.setLineWidth(2.0)
    end
    lg.arc("line", "open", ex, ey, ringR, startRingAng, startRingAng + sweepAng, 28)

    local tipX = ex + cos(startRingAng + sweepAng) * ringR
    local tipY = ey + sin(startRingAng + sweepAng) * ringR
    if isRingFull then
      lg.setColor(1, 1, 1, aMul)
      lg.circle("fill", tipX, tipY, 2.6, 12)
    else
      lg.setColor(1.0, 107 / 255, 129 / 255, aMul) -- #ff6b81
      lg.circle("fill", tipX, tipY, 2.0, 12)
    end
  end

  lg.setLineWidth(1)
  return true
end

-- Exact 1:1 port of enemyDecorators.js:drawCommonEnemyGroundDecorations (world space)
function M.drawCommonEnemyGroundDecorations(e, frameCount, mobAlpha)
  local lg = love.graphics
  local fc = frameCount or 0
  local aMul = mobAlpha or 1.0
  local er = e.radius or 12
  local ex, ey = e.x, e.y
  local isFlying = (e.baseType == "BAT" or e.baseType == "NECRO")
  local shadowBob = (e.baseType == "BAT") and (sin(fc * 0.42) * 1.2) or 0
  local shadowR = (e.baseType == "ZOMBIE") and (er * 1.38) or er
  local shadowY = ey + shadowR * (isFlying and 0.95 or 0.8) + shadowBob

  -- Caustic landing splash shockwave
  if (e.landingSplashTimer or 0) > 0 then
    local splashProg = 1 - (e.landingSplashTimer / 16)
    local splashR = er * (1.1 + splashProg * 1.6)
    lg.setColor(0, 206 / 255, 201 / 255, 0.85 * (1 - splashProg) * aMul)
    lg.setLineWidth(max(0.5, 2.4 * (1 - splashProg * 0.6)))
    lg.ellipse("line", ex, shadowY, splashR, splashR * 0.46, 24)
    lg.setColor(46 / 255, 204 / 255, 113 / 255, 0.75 * (1 - splashProg) * aMul)
    for sp = 0, 3 do
      local spA = sp * (PI * 0.5) + splashProg * 0.8
      local spDist = splashR * 0.85
      lg.rectangle("fill", ex + cos(spA) * spDist - 1.5, shadowY + sin(spA) * (spDist * 0.45) - 1.5, 3, 3)
    end
    lg.setLineWidth(1)
  end

  -- Directional dashed leap anticipation + landing reticle
  if e.leapState == "windup" then
    local windupProg = min(1, (e.leapTimer or 0) / max(1, e.leapDuration or 12))
    local targetDist = min(145, (e.leapSpeed or 9) * 14)
    local lAng = e.leapAngle or 0
    local targetX = ex + cos(lAng) * targetDist
    local targetY = shadowY + sin(lAng) * targetDist * 0.55

    vg.push()
    vg.setAlpha(aMul)
    vg.setStrokeColor(0, 206 / 255, 201 / 255, 0.4 + windupProg * 0.55)
    vg.setLineWidth(2.2)
    vg.setLineDash({ 5, 4 })
    vg.setLineDashOffset(-fc * 1.5)
    vg.beginPath()
    vg.moveTo(ex, shadowY)
    vg.lineTo(targetX, targetY)
    vg.stroke()
    vg.setLineDash(nil)
    vg.pop()

    local targetRadius = (er + 6) * (0.8 + windupProg * 0.4)
    lg.setColor(0, 206 / 255, 201 / 255, (0.12 + windupProg * 0.18) * aMul)
    lg.ellipse("fill", targetX, targetY, targetRadius, targetRadius * 0.45, 24)
    lg.setColor(1.0, 71 / 255, 87 / 255, (0.65 + windupProg * 0.35) * aMul)
    lg.setLineWidth(2.0)
    lg.ellipse("line", targetX, targetY, targetRadius, targetRadius * 0.45, 24)

    lg.setColor(1, 1, 1, aMul)
    lg.setLineWidth(1.4)
    lg.line(targetX - 4, targetY, targetX + 4, targetY)
    lg.line(targetX, targetY - 3, targetX, targetY + 3)
    lg.setLineWidth(1)
  end

  -- Smooth 700ms emergence rift (worms vs flying/spectral vs ground/miniboss)
  if (e.emergeTimer or 0) > 0 then
    local emergeDuration = max(1, e.emergeDuration or 42)
    local progress = max(0, min(1, 1 - (e.emergeTimer / emergeDuration)))
    local openT = min(1, progress / 0.25)
    local openEase = 1 - (1 - openT) * (1 - openT)
    local closeT = max(0, (progress - 0.78) / 0.22)
    local closeEase = 1 - closeT * closeT
    local riftScale = max(0.05, openEase * closeEase)
    local riftAlpha = aMul * closeEase
    local groundRadius = er * 1.45
    local et = e.baseType
    local isWorm = (et == "SPLITTER" or et == "SPLITTER_MINI" or et == "TRAIL_CRAWLER")
    local isSpectralOrFly = (et == "BAT" or et == "BLOOD_GARGOYLE" or et == "MIRROR_BANSHEE" or et == "SPECTRAL_STALKER")

    if isWorm then
      local bileRadius = groundRadius * 1.25 * riftScale
      local pulse = 1 + sin(fc * 0.24) * 0.04
      lg.setColor(2 / 255, 24 / 255, 20 / 255, 0.86 * riftAlpha)
      lg.ellipse("fill", ex, shadowY, bileRadius * 0.90, bileRadius * 0.43, 24)
      lg.setColor(14 / 255, 118 / 255, 96 / 255, 0.80 * riftAlpha)
      lg.setLineWidth(2.2)
      lg.ellipse("line", ex, shadowY, bileRadius * pulse, bileRadius * 0.48 * pulse, 24)

      -- Soft expanding ripple ring
      local rippleR = groundRadius * (0.45 + 0.95 * progress)
      lg.setColor(0, 206 / 255, 201 / 255, (1 - progress) * 0.48 * aMul)
      lg.setLineWidth(1.5)
      lg.ellipse("line", ex, shadowY, rippleR, rippleR * 0.46, 24)

      -- 4 softly rising bubbles
      for b = 0, 3 do
        local bp = (progress * 1.35 + b * 0.21) % 1.0
        local bA = b * 1.57 + 0.4 + fc * 0.03
        local bDist = groundRadius * (0.28 + (b % 2) * 0.34)
        local bx = ex + cos(bA) * bDist
        local by = shadowY + sin(bA) * (bDist * 0.42) - bp * (er * 1.15)
        local bR = max(1.0, (2.2 + (b % 2) * 0.8) * (1 - bp * 0.45))
        local ba = sin(bp * PI) * 0.78 * riftAlpha
        if b % 2 == 0 then
          lg.setColor(46 / 255, 204 / 255, 113 / 255, ba)
        else
          lg.setColor(0, 206 / 255, 201 / 255, ba)
        end
        lg.circle("fill", bx, by, bR, 10)
      end
    elseif isSpectralOrFly then
      local mistR = groundRadius * 1.15 * riftScale
      lg.setColor(24 / 255, 10 / 255, 34 / 255, 0.72 * riftAlpha)
      lg.ellipse("fill", ex, shadowY, mistR * 1.05, mistR * 0.48, 24)
      lg.setColor(155 / 255, 89 / 255, 182 / 255, 0.42 * riftAlpha)
      lg.ellipse("fill", ex, shadowY, mistR * 0.70, mistR * 0.32, 20)
      -- Thin arcane ring pulse
      local ringR = groundRadius * (0.45 + 0.95 * progress)
      lg.setColor(190 / 255, 90 / 255, 210 / 255, (1 - progress) * 0.55 * aMul)
      lg.setLineWidth(1.5)
      lg.ellipse("line", ex, shadowY, ringR, ringR * 0.46, 24)
      -- 5 rising shadow/crimson motes
      for m = 0, 4 do
        local mp = (progress * 1.3 + m * 0.19) % 1.0
        local mA = m * 1.256 + fc * 0.045
        local mDist = groundRadius * (0.25 + (m % 3) * 0.24)
        local mx = ex + cos(mA) * mDist
        local my = shadowY + sin(mA) * (mDist * 0.44) - mp * (er * 1.35)
        local ma = sin(mp * PI) * 0.80 * riftAlpha
        if m % 2 == 0 then
          lg.setColor(168 / 255, 85 / 255, 247 / 255, ma)
        else
          lg.setColor(235 / 255, 64 / 255, 92 / 255, ma)
        end
        lg.circle("fill", mx, my, max(1.0, 2.3 * (1 - mp * 0.4)), 8)
      end
    else
      local isHeavy = e.isMiniBoss or e.isElite
      local rx = groundRadius * riftScale
      local ry = rx * 0.46
      -- Dark abyssal/earthen rift ellipse
      lg.setColor(18 / 255, 11 / 255, 18 / 255, 0.84 * riftAlpha)
      lg.ellipse("fill", ex, shadowY, rx, ry, 24)
      -- Subtle glowing outer rim
      if isHeavy then
        lg.setColor(224 / 255, 64 / 255, 120 / 255, 0.78 * riftAlpha)
      else
        lg.setColor(214 / 255, 96 / 255, 64 / 255, 0.62 * riftAlpha)
      end
      lg.setLineWidth(isHeavy and 2.4 or 1.8)
      lg.ellipse("line", ex, shadowY, rx * 1.04, ry * 1.04, 24)

      -- Soft expanding ripple ring
      local rippleR = groundRadius * (0.45 + 0.95 * progress)
      if isHeavy then
        lg.setColor(185 / 255, 78 / 255, 224 / 255, (1 - progress) * 0.56 * aMul)
      else
        lg.setColor(235 / 255, 112 / 255, 78 / 255, (1 - progress) * 0.46 * aMul)
      end
      lg.setLineWidth(1.5)
      lg.ellipse("line", ex, shadowY, rippleR, rippleR * 0.46, 24)

      -- 5 tiny rising soil/ember motes
      for m = 0, 4 do
        local mp = (progress * 1.25 + m * 0.18) % 1.0
        local mA = m * 1.256 + 0.35 + fc * 0.03
        local mDist = groundRadius * (0.28 + (m % 3) * 0.22)
        local mx = ex + cos(mA) * mDist
        local my = shadowY + sin(mA) * (mDist * 0.42) - mp * (er * 1.2)
        local ma = sin(mp * PI) * 0.75 * riftAlpha
        if m % 2 == 0 then
          lg.setColor(isHeavy and (232 / 255) or (243 / 255), isHeavy and (92 / 255) or (156 / 255), isHeavy and (168 / 255) or (82 / 255), ma)
        else
          lg.setColor(112 / 255, 84 / 255, 68 / 255, ma)
        end
        lg.circle("fill", mx, my, max(1.0, 2.0 * (1 - mp * 0.35)), 8)
      end
    end
    lg.setLineWidth(1)
  end

  -- Active predatory charge radial gradient sector
  if e.isCharging and (e.chargeWindupTimer or 0) > 0 then
    local windupMax = max(1, e.chargeWindupMax or 35)
    local windupRatio = max(0, min(1, 1 - (e.chargeWindupTimer / windupMax)))
    local threatR = er * 2.2
    local syOff = shadowY - ey

    vg.push()
    vg.translate(ex, ey)
    vg.rotate(e.chargeAngle or 0)
    vg.setAlpha(aMul)

    local grad = vg.radialGradientCompiled(0, syOff, 4, 0, syOff, threatR, CHARGE_GRAD_STOPS)
    vg.setFillGradient(grad)
    vg.beginPath()
    vg.moveTo(0, syOff)
    vg.arc(0, syOff, threatR, -PI * 0.42, PI * 0.42, false, 20)
    vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)

    vg.setStrokeColor(1.0, 71 / 255, 87 / 255, 0.6 + windupRatio * 0.4)
    vg.setLineWidth(2.6)
    vg.beginPath()
    vg.arc(0, syOff, threatR, -PI * 0.42, PI * 0.42, false, 20)
    vg.stroke()

    vg.setStrokeColor("#ffffff")
    vg.setLineWidth(1.8)
    vg.beginPath()
    vg.arc(0, syOff, threatR * max(0.2, windupRatio), -PI * 0.42, PI * 0.42, false, 20)
    vg.stroke()

    vg.pop()
  end

  return shadowY
end

local function applyEmergenceDeformation(e, yOff, sx, sy)
  if (e.emergeTimer or 0) <= 0 then
    return yOff, sx, sy
  end
  local dur = max(1, e.emergeDuration or 42)
  local prog = max(0, min(1, 1 - (e.emergeTimer / dur)))
  local bodyP = max(0, min(1, (prog - 0.12) / 0.88))
  local inv = 1 - bodyP
  local easeOut = 1 - inv * inv * inv
  local settleX, settleY = 1, 1
  if bodyP > 0.82 then
    local settle = sin(((bodyP - 0.82) / 0.18) * PI)
    settleX = 1 + settle * 0.08
    settleY = 1 - settle * 0.06
  end
  local emSx = (0.35 + 0.65 * easeOut) * settleX
  local emSy = (0.20 + 0.80 * easeOut) * settleY
  local er = e.radius or 14
  local et = e.baseType
  if et == "BAT" or et == "BLOOD_GARGOYLE" or et == "MIRROR_BANSHEE" or et == "SPECTRAL_STALKER" then
    yOff = yOff - (1 - easeOut) * (er * 0.55)
  else
    yOff = yOff + (1 - easeOut) * (er * 0.85)
  end
  return yOff, sx * emSx, sy * emSy
end

-- Returns xOff, yOff, rot, sx, sy matching enemyDecorators.js:applyKinematicDeformations
function M.computeKinematicDeformation(e, kragdorCfg)
  local xOff, yOff, rot, sx, sy = 0, 0, 0, 1, 1
  local jumpZ = e.jumpZ or 0
  if e.isCrawler then
    yOff = -max(0, jumpZ)
    if jumpZ > 0 then
      sx, sy = 1.28, 0.78
    elseif e.leapState == "windup" then
      local tension = sin(min(1, (e.leapTimer or 0) / max(1, e.leapDuration or 12)) * PI)
      sx, sy = 1 - tension * 0.22, 1 + tension * 0.18
    elseif e.leapState == "landing" then
      local impact = 1 - min(1, (e.leapTimer or 0) / max(1, e.leapDuration or 8))
      sx, sy = 1 + impact * 0.35, 1 - impact * 0.3
    end
    yOff, sx, sy = applyEmergenceDeformation(e, yOff, sx, sy)
    return xOff, yOff, rot, sx, sy
  end

  if kragdorCfg and (e.roarMarkTimer or 0) > (kragdorCfg.vulnerableDuration - 18) then
    local age = kragdorCfg.vulnerableDuration - e.roarMarkTimer
    local recoil = sin(age * 0.85) * (1 - age / 18)
    xOff = recoil * 1.8
    rot = recoil * 0.065
  end

  if jumpZ > 0 then
    yOff = -jumpZ
    sx, sy = 1.28, 0.78
  elseif e.leapState == "windup" then
    local windupProg = min(1, (e.leapTimer or 0) / max(1, e.leapDuration or 12))
    local s = sin(windupProg * PI) * 0.28
    sx, sy = 1 + s, 1 - s
    xOff = xOff + (math.random() - 0.5) * 1.5
  elseif e.leapState == "landing" then
    local landProg = min(1, (e.leapTimer or 0) / max(1, e.leapDuration or 8))
    sx = 1 + (1 - landProg) * 0.35
    sy = 1 - (1 - landProg) * 0.30
  end

  yOff, sx, sy = applyEmergenceDeformation(e, yOff, sx, sy)
  return xOff, yOff, rot, sx, sy
end

function M.drawSplitterMiniJumpTrail(e, mobAlpha)
  if e.baseType ~= "SPLITTER_MINI" or (e.jumpZ or 0) <= 0 then return end
  local lg = love.graphics
  local er = e.radius or 9
  local ang = e.leapAngle or e.moveAngle or (((e.facing or 1) < 0) and math.pi or 0)
  local dx, dy = -math.cos(ang), -math.sin(ang)
  local y = e.y - e.jumpZ
  local aBase = mobAlpha or 1.0
  local drops = {
    { 0.75, 0.56, 0.42 },
    { 1.38, 0.40, 0.30 },
    { 1.92, 0.25, 0.20 },
  }
  for _, d in ipairs(drops) do
    local px = e.x + dx * er * d[1]
    local py = y + dy * er * d[1]
    local r = er * d[2]
    lg.setColor(12 / 255, 16 / 255, 26 / 255, d[3] * 0.55 * aBase)
    lg.circle("fill", px, py, r + 1.0, 10)
    lg.setColor(56 / 255, 235 / 255, 212 / 255, d[3] * aBase)
    lg.circle("fill", px, py, r, 10)
  end
end

-- Exact 1:1 port of enemyDecorators.js:drawEnemyStatusOverlays (world space)
function M.drawEnemyStatusOverlays(e, frameCount, mobAlpha)
  if not initialized then M.init() end
  local fc = frameCount or 0
  local aMul = mobAlpha or 1.0
  local er = (e.radius and e.radius > 0) and e.radius or 12
  local hasRoarMark = (e.roarMarkTimer or 0) > 0 and e.isVulnerable and (e.vulnerableTimer or 0) > 0
  local isStunned = (e.stunTimer or 0) > 0
  local isAiming = (not isStunned) and (e.combatState == "WINDUP" or e.lanceState == "aim" or e.flameState == "aim" or e.dashState == "aim")
  local isVuln = e.isVulnerable and (e.vulnerableTimer or 0) > 0

  local hasPoison = (e.acidBurnTimer or 0) > 0 or ((e.acidStacks or 0) > 0 and (e.acidStackTimer or 0) > 0)
  local hasFire = (e.fireBurnTimer or 0) > 0
  local hasFreeze = (e.freezeTimer or 0) > 0
  local statusMask = (hasPoison and 1 or 0) + (hasFire and 2 or 0) + (hasFreeze and 4 or 0)

  if not hasRoarMark and not isStunned and not isVuln and not e.isElite and not isAiming and statusMask == 0 then
    return
  end

  local lg = love.graphics
  local ex, ey = e.x, e.y

  if hasRoarMark then
    kragdorUlt.drawAffliction(e, fc, ex, ey, aMul)
  end

  -- Two orbiting stun spheres (#ead07d)
  if isStunned and not hasRoarMark then
    lg.setColor(234 / 255, 208 / 255, 125 / 255, aMul)
    local sy = ey - er * 1.35 - 7
    local facing = e.facing or 1
    for i = 0, 1 do
      local ox = (i == 0 and -5 or 5) * facing
      lg.circle("fill", ex + ox, sy + sin(fc * 0.15 + i * PI) * 2, 1.8, 10)
    end
  end

  -- Vulnerability brackets [ ] (#ed8476)
  if isVuln and not hasRoarMark then
    lg.setColor(237 / 255, 132 / 255, 118 / 255, aMul)
    lg.setLineWidth(1.8)
    local br = er + 4
    lg.line(ex - (br - 2), ey - 4, ex - br, ey - 4, ex - br, ey + 4, ex - (br - 2), ey + 4)
    lg.line(ex + (br - 2), ey - 4, ex + br, ey - 4, ex + br, ey + 4, ex + (br - 2), ey + 4)
    lg.setLineWidth(1)
  end

  -- Elite Crown colored by eliteMod (batched in crownBatch when active)
  if e.isElite then
    local mod = e.eliteMod
    local cy = ey - er * 1.35 - (isStunned and 17 or 7)
    if statusBatchActive and crownBatch and crownBatch:getCount() < 128 then
      local q = crownQuads[mod] or crownQuads.DEFAULT
      crownBatch:setColor(aMul, aMul, aMul, aMul)
      crownBatch:add(q, math.floor(ex - 8 + 0.5), math.floor(cy - 9 + 0.5))
    else
      local cr, cg, cb
      if mod == "HASTE" then
        cr, cg, cb = 234 / 255, 208 / 255, 125 / 255 -- #ead07d
      elseif mod == "TOXIC" then
        cr, cg, cb = 133 / 255, 201 / 255, 128 / 255 -- #85c980
      elseif mod == "FROST" then
        cr, cg, cb = 149 / 255, 212 / 255, 232 / 255 -- #95d4e8
      else
        cr, cg, cb = 128 / 255, 200 / 255, 191 / 255 -- #80c8bf
      end
      lg.setColor(cr, cg, cb, aMul)
      lg.polygon("fill",
        ex - 6, cy + 3,
        ex - 7, cy - 3,
        ex - 2, cy,
        ex,     cy - 5,
        ex + 2, cy,
        ex + 7, cy - 3,
        ex + 6, cy + 3)
      lg.setColor(17 / 255, 21 / 255, 27 / 255, aMul) -- #11151b
      lg.setLineWidth(1.3)
      lg.polygon("line",
        ex - 6, cy + 3,
        ex - 7, cy - 3,
        ex - 2, cy,
        ex,     cy - 5,
        ex + 2, cy,
        ex + 7, cy - 3,
        ex + 6, cy + 3)
      lg.setLineWidth(1)
    end
  end

  -- Vertical loading attack alert bar above head (un-mirrored)
  if isAiming then
    local prog = 0
    if e.combatState == "WINDUP" then
      prog = computeWindupProgress(e)
    elseif e.lanceState == "aim" then
      prog = min(1, max(0, 1 - ((e.lanceTimer or 0) / 20)))
    elseif e.flameState == "aim" then
      prog = min(1, max(0, 1 - ((e.flameTimer or 0) / 23)))
    elseif e.dashState == "aim" then
      prog = computeDashAimProgress(e)
    end
    local pulse = (prog > 0.82) and (sin(fc * 0.45) * 1.5) or 0
    local ay = ey - er * 1.35 - (isStunned and 21 or (e.isElite and 19 or 9)) + pulse

    lg.setColor(15 / 255, 12 / 255, 14 / 255, 0.88 * aMul)
    lg.rectangle("fill", ex - 3.5, ay - 9, 7, 10, 2, 2)

    if prog > 0.85 then
      lg.setColor(1, 1, 1, aMul)
    else
      lg.setColor(1.0, 71 / 255, 87 / 255, aMul)
    end
    lg.setLineWidth(1.2)
    lg.rectangle("line", ex - 3.5, ay - 9, 7, 10, 2, 2)

    local fillH = 7.5 * prog
    lg.rectangle("fill", ex - 2, ay + 0.2 - fillH, 4, fillH)
    lg.setLineWidth(1)
  end

  -- Up to 3 side-by-side 24x24 status icons (un-mirrored, zero per-frame alloc)
  local activeIcons = STATUS_COMBOS[statusMask]
  local nIcons = #activeIcons
  if nIcons > 0 then
    local iconY = ey - er * 1.35 - 11
    if isAiming then iconY = iconY - 14 end
    if e.isElite then iconY = iconY - 11 end
    if isStunned then iconY = iconY - 9 end
    if e.isMiniBoss then iconY = ey - er * 1.5 - 28 end

    local gap = 17
    local totalW = (nIcons - 1) * gap
    local startX = ex - totalW * 0.5
    if statusBatchActive and statusIconBatch then
      for i = 1, nIcons do
        local iconX = startX + (i - 1) * gap
        local bob = sin(fc * 0.12 + (i - 1) * 1.5) * 1.5
        local kind = activeIcons[i]
        local quad = statusQuads[kind]
        if quad and statusIconBatch:getCount() < 256 then
          statusIconBatch:setColor(aMul, aMul, aMul, aMul)
          statusIconBatch:add(quad, math.floor(iconX - 12 + 0.5), math.floor(iconY + bob - 12 + 0.5))
        end
      end
    else
      lg.setColor(1, 1, 1, aMul)
      for i = 1, nIcons do
        local iconX = startX + (i - 1) * gap
        local bob = sin(fc * 0.12 + (i - 1) * 1.5) * 1.5
        local kind = activeIcons[i]
        local canvas = (kind == "poison") and poisonCanvas or ((kind == "fire") and fireCanvas or snowflakeCanvas)
        if canvas then
          lg.draw(canvas, math.floor(iconX - 12 + 0.5), math.floor(iconY + bob - 12 + 0.5))
        end
      end
    end
  end
end

return M
