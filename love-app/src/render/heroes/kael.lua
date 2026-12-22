-- Kael (ROGUE) procedural GPU vector renderer (11-layer 2.5D Shadow Phase Assassin).
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")
local kaelUlt = require("src.render.kaelUlt")

local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

local function drawVoidSeal(x, y, size, color)
  mat.skinLine({
    { x, y - size },
    { x + size * 0.65, y },
    { x, y + size },
    { x - size * 0.65, y },
    { x, y - size }
  }, color, 0.35)
  mat.skinLine({ { x, y - size * 0.45 }, { x, y + size * 0.45 } }, color, 0.3)
end

local function drawRoundedRectPath(x, y, w, h, r)
  vg.beginPath()
  vg.roundRectPath(x, y, w, h, r)
end

function M.draw(charDef, state, opts)
  opts = opts or {}
  state = state or {}

  local bob = opts.bob or 0
  local legSwing = opts.legSwing or 0
  local capeWave = opts.capeWave or 0
  local tFrame = opts.tFrame or 0
  local isPhasing = opts.isPhasing or false
  local isAttacking = opts.isAttacking or false
  local invisTimer = opts.invisTimer or 0

  local effectiveInvis = (invisTimer > 0 and invisTimer) or (state.invisTimer and state.invisTimer > 0 and state.invisTimer) or (isPhasing and 180 or 0)
  local phase = kaelUlt.getPhaseProgress(effectiveInvis)
  local isPhaseActive = isPhasing or phase.active

  local cCol = (charDef and charDef.color) or {}
  local scale = opts.scale or state.scale or 1
  local isDetailed = scale >= 1.5

  local cowlBase = cCol.cowlBase or "#1a1429"
  local cowlShadow = cCol.cowlShadow or "#0a0713"
  local cowlHigh = cCol.cowlHighlight or "#3f3358"
  local cowlFold = cCol.cowlFold or "#221936"

  local maskBase = cCol.maskBase or "#11121c"
  local maskFacetLight = cCol.maskFacetLight or "#282a3d"
  local maskSilver = cCol.maskSilver or "#cbd5e1"
  local maskSilverBright = cCol.maskSilverBright or "#f8fafc"

  local eyeGlow = isPhaseActive and "#f3e8ff" or (cCol.eyeGlowCyan or "#38bdf8")
  local eyeGlowCyan = isPhaseActive and "#bae6fd" or (cCol.eyeGlowCyan or "#38bdf8")
  local eyeCore = "#ffffff"
  local eyeMist = isPhaseActive and "rgba(243, 232, 255, 0.90)" or (cCol.eyeMist or "rgba(168, 85, 247, 0.45)")
  local eyeMistCyan = isPhaseActive and "rgba(186, 230, 253, 0.85)" or (cCol.eyeMistCyan or "rgba(56, 189, 248, 0.40)")

  local leatherDark = cCol.leatherDark or "#0c0f17"
  local leatherMid = cCol.leatherMid or "#1a1e29"
  local leatherLight = cCol.leatherLight or "#2c3345"
  local leatherEdgeWear = cCol.leatherEdgeWear or "#475569"
  local leatherStitch = cCol.leatherStitch or "#818cf8"

  local silverPlate = cCol.silverPlate or "#64748b"
  local silverHigh = cCol.silverHighlight or "#cbd5e1"
  local silverGlint = cCol.silverGlint or "#ffffff"
  local obsidianMetal = cCol.obsidianMetal or "#1e2230"

  local gemPurple = cCol.gemPurple or "#a855f7"
  local gemPurpleBright = cCol.gemPurpleBright or "#f3e8ff"
  local vacuumCyan = cCol.vacuumCyan or "#38bdf8"
  local vacuumCyanBright = cCol.vacuumCyanBright or "#bae6fd"
  local rimLightAstral = cCol.rimLightAstral or "rgba(56, 189, 248, 0.40)"

  local flaskGlass = cCol.flaskGlass or "rgba(186, 230, 253, 0.55)"
  local flaskLiquid = cCol.flaskLiquid or "#9333ea"

  local kunaiSteel = cCol.kunaiSteel or "#64748b"
  local kunaiSteelLight = cCol.kunaiSteelLight or "#cbd5e1"
  local kunaiRing = cCol.kunaiRing or "#38bdf8"
  local kunaiHilt = cCol.kunaiHilt or "#1a1429"

  local bladeEdgeGlow = state.evolvedSword and "#f1c40f" or (isPhaseActive and "#f3e8ff" or (cCol.bladeEdgeGlow or "#c084fc"))
  local bladeGlint = "#ffffff"

  local pantsCol = cCol.pants or "#1c182b"
  local bootsCol = cCol.boots or "#0c0f17"
  local bootsDark = cCol.bootsDark or "#06070a"

  local capeBase = cCol.capeBase or "#141021"
  local capeInner = cCol.capeInner or "#080a12"
  local capeEthereal = cCol.capeEthereal or "#6b21a8"
  local capeGlow = isPhaseActive and "rgba(243, 232, 255, 0.85)" or (cCol.capeGlow or "rgba(168, 85, 247, 0.45)")

  -- 0. Vacuum & Shadow Phase Phenomena (ground rift + rising embers)
  if isPhaseActive then
    vg.push()
    local intensity = phase.phaseIntensity
    local runePulse = math_sin(tFrame * 0.2) * 2.0 * intensity
    local riftRx = (17.0 + runePulse) * intensity
    local riftRy = (4.5 + runePulse * 0.25) * intensity

    if riftRx > 0.5 then
      local groundGlow = vg.radialGradient(0, 15.0, 1, 0, 15.0, riftRx + 6, {
        { 0.0, "#0d0b16dd" },
        { 0.6, "#3b126388" },
        { 0.9, "#38bdf833" },
        { 1.0, "#00000000" }
      })
      vg.setFillGradient(groundGlow)
      vg.fillEllipse(0, 15.0, riftRx + 6, riftRy + 3, 0)

      vg.setStrokeColor(vacuumCyan)
      vg.setLineWidth(1.3)
      vg.strokeEllipse(0, 15.0, riftRx, riftRy, 0)

      vg.setStrokeColor(gemPurpleBright)
      vg.setLineWidth(0.8)
      vg.setLineDash({ 3, 5 })
      vg.strokeEllipse(0, 15.0, riftRx * 0.75, riftRy * 0.75, tFrame * 0.04)
      vg.setLineDash(nil)

      drawVoidSeal(0, 15.0, 3.2 * intensity, "#f3e8ff")
    end

    for p = 0, 4 do
      local pPhase = (tFrame * 0.08 + p * 1.3) % 4
      local px = -9 + (p * 4.5) + math_sin(tFrame * 0.12 + p) * 3
      local py = 14 - pPhase * 7.5
      vg.setFillColor((p % 2 == 0) and vacuumCyanBright or gemPurpleBright)
      vg.fillRect(px, py, 1.2, 1.2)
    end
    vg.pop()
  end

  -- 1. Spectral Tattered Cape
  vg.push()
  local cWave = math_abs(capeWave * 0.85)
  local fragmentStretch = isPhaseActive and (phase.phaseIntensity * 7.5) or 0
  local fragmentDrift = isPhaseActive and (math_sin(tFrame * 0.18) * 3 * phase.phaseIntensity) or 0

  vg.setFillColor(capeInner)
  vg.beginPath()
  vg.moveTo(-4.0, -2.5 + bob)
  vg.lineTo(1.0, -2.5 + bob)
  vg.lineTo(-2.0, 7.0 + bob)
  vg.lineTo(-4.5, 13.0 + bob)
  vg.lineTo(-8.0 - cWave * 0.5 - fragmentDrift * 0.5, 19.0 + bob + fragmentStretch * 0.7)
  vg.lineTo(-12.0 - cWave * 0.9 - fragmentDrift * 0.8, 18.0 + bob + fragmentStretch * 0.8)
  vg.lineTo(-15.5 - cWave * 1.2 - fragmentDrift, 13.0 + bob + fragmentStretch * 0.5)
  vg.lineTo(-7.0, -0.5 + bob)
  vg.closePath()
  vg.fill()

  local capeGrad = vg.linearGradient(-4, -3 + bob, -11, 20 + bob + fragmentStretch, {
    { 0.0, capeBase },
    { 0.35, "#24163f" },
    { 0.72, "#4a1b78" },
    { 1.0, isPhaseActive and "#9333ea" or capeEthereal }
  })
  vg.setFillGradient(capeGrad)
  vg.beginPath()
  vg.moveTo(-3.5, -2.5 + bob)
  vg.lineTo(0.5, -2.5 + bob)
  vg.lineTo(-1.5, 6.5 + bob)
  vg.lineTo(-3.8, 11.5 + bob)
  vg.lineTo(-5.5 - cWave * 0.35 - fragmentDrift * 0.4, 17.5 + bob + fragmentStretch * 0.7)
  vg.lineTo(-4.8, 13.5 + bob)
  vg.lineTo(-8.8 - cWave * 0.6 - fragmentDrift * 0.7, 19.8 + bob + fragmentStretch * 1.0)
  vg.lineTo(-7.8, 12.8 + bob)
  vg.lineTo(-12.8 - cWave * 0.85 - fragmentDrift * 0.9, 18.2 + bob + fragmentStretch * 0.85)
  vg.lineTo(-11.0, 10.0 + bob)
  vg.lineTo(-15.5 - cWave * 1.15 - fragmentDrift * 1.1, 14.5 + bob + fragmentStretch * 0.6)
  vg.lineTo(-6.8, -0.5 + bob)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(capeGlow)
  vg.setLineWidth(isPhaseActive and 1.4 or 1.0)
  vg.stroke()

  if isPhaseActive and phase.phaseIntensity > 0.2 then
    local fAlpha = phase.phaseIntensity * 0.75
    vg.setFillColor({ 168 / 255, 85 / 255, 247 / 255, fAlpha })
    vg.fillRect(-10.5 - cWave * 0.7 - fragmentDrift, 22.0 + bob + fragmentStretch * 0.8, 1.8, 3.2)
    vg.setFillColor({ 56 / 255, 189 / 255, 248 / 255, fAlpha * 0.9 })
    vg.fillRect(-14.5 - cWave * 1.0 - fragmentDrift * 1.2, 17.0 + bob + fragmentStretch * 0.6, 1.4, 2.6)
  end

  local ashY1 = 18.0 + bob + fragmentStretch * 0.5 - ((tFrame * 0.4) % 10)
  local ashY2 = 15.0 + bob + fragmentStretch * 0.4 - ((tFrame * 0.35 + 4) % 9)
  vg.setFillColor(isPhaseActive and vacuumCyanBright or "rgba(216, 180, 254, 0.85)")
  vg.fillRect(-9.5 - cWave * 0.6, ashY1, 1.2, 1.2)
  vg.setFillColor(isPhaseActive and vacuumCyan or "rgba(56, 189, 248, 0.75)")
  vg.fillRect(-13.5 - cWave * 0.9, ashY2, 1.0, 1.0)
  vg.pop()

  -- 2. Twin Crossed Dorsal Astral Blades ('X' Scabbards)
  local showDorsalBlades = true
  if state.showDorsalBlades ~= nil then
    showDorsalBlades = state.showDorsalBlades
  end
  if showDorsalBlades then
    local bladeConfigs = {
      { ang = -0.65, xOff = -5.0, yOff = -3.5, isFront = false },
      { ang =  0.55, xOff = -3.0, yOff = -3.5, isFront = true }
    }
    for _, cfg in ipairs(bladeConfigs) do
      if isAttacking and cfg.isFront then
        vg.push()
        vg.translate(cfg.xOff, cfg.yOff + bob)
        vg.rotate(cfg.ang)
        vg.setFillColor(leatherDark)
        vg.fillRect(-1.5, -4, 3.0, 12)
        vg.setStrokeColor(silverPlate)
        vg.setLineWidth(0.7)
        vg.strokeRect(-1.5, -4, 3.0, 12)
        vg.setFillColor(state.evolvedSword and bladeEdgeGlow or gemPurple)
        vg.fillRect(-0.5, 0, 1.0, 4)
        vg.pop()
      else
        vg.push()
        vg.translate(cfg.xOff, cfg.yOff + bob)
        vg.rotate(cfg.ang)

        vg.setFillColor(state.evolvedSword and "#715017" or leatherDark)
        vg.fillRect(-1.6, -2.5, 3.2, 14)
        vg.setFillColor(silverPlate)
        vg.fillRect(-1.8, 8.5, 3.6, 2.5)
        vg.fillRect(-1.8, -2.5, 3.6, 1.2)

        vg.setFillColor(state.evolvedSword and bladeEdgeGlow or gemPurple)
        vg.fillRect(-0.6, 0.5, 1.2, 5.5)
        vg.setFillColor(gemPurpleBright)
        vg.fillRect(-0.3, 2.0, 0.6, 2.0)

        if isDetailed then
          drawVoidSeal(0, 5.5, 1.4, "#b9a4d0")
        end

        vg.setFillColor(silverPlate)
        vg.beginPath()
        vg.moveTo(-3.8, -2.8)
        vg.lineTo(3.8, -2.8)
        vg.lineTo(2.2, -4.0)
        vg.lineTo(-2.2, -4.0)
        vg.closePath()
        vg.fill()
        vg.setFillColor(silverHigh)
        vg.fillRect(-3.0, -3.4, 6.0, 0.7)

        vg.setFillColor(leatherDark)
        vg.fillRect(-1.2, -8.8, 2.4, 4.8)
        vg.setStrokeColor(silverHigh)
        vg.setLineWidth(0.6)
        vg.beginPath()
        vg.moveTo(-1.2, -7.6)
        vg.lineTo(1.2, -6.6)
        vg.moveTo(-1.2, -5.6)
        vg.lineTo(1.2, -4.6)
        vg.stroke()

        vg.push()
        vg.translate(0, -9.6)
        vg.rotate(math_pi / 4)
        vg.setFillColor(silverPlate)
        vg.fillRect(-1.6, -1.6, 3.2, 3.2)
        vg.setFillColor(gemPurple)
        vg.fillRect(-0.9, -0.9, 1.8, 1.8)
        vg.setFillColor("#ffffff")
        vg.fillRect(-0.4, -0.4, 0.8, 0.8)
        vg.pop()

        vg.pop()
      end
    end
  end

  -- Translucent spectral body pass (mask & eyes rendered afterwards at high contrast)
  vg.push()
  if isPhaseActive then
    vg.mulAlpha(phase.bodyAlpha)
  end

  -- 3. Anatomical legs, crossed shin wraps & Shinobi Tabi boots
  local lSwing = legSwing * 0.32
  local legLeftX = -5.8 - lSwing
  local legRightX = 0.5 + lSwing

  vg.setFillColor(pantsCol)
  vg.fillRect(legLeftX, 6.5 + bob, 4.4, 5.8)
  vg.fillRect(legRightX, 6.5 + bob, 4.4, 5.8)

  vg.setFillColor(leatherDark)
  vg.fillRect(legLeftX, 6.5 + bob, 1.2, 5.8)
  vg.fillRect(legRightX + 3.2, 6.5 + bob, 1.2, 5.8)

  vg.setFillColor(leatherMid)
  vg.fillRect(legLeftX + 0.4, 9.8 + bob, 3.8, 2.2)
  vg.fillRect(legRightX + 0.4, 9.8 + bob, 3.8, 2.2)
  vg.setFillColor(silverHigh)
  vg.fillRect(legLeftX + 2.0, 10.4 + bob, 0.8, 0.8)
  vg.fillRect(legRightX + 2.0, 10.4 + bob, 0.8, 0.8)

  vg.setStrokeColor(leatherStitch)
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(legLeftX + 0.5, 7.2 + bob)
  vg.lineTo(legLeftX + 3.9, 9.4 + bob)
  vg.moveTo(legLeftX + 3.9, 7.2 + bob)
  vg.lineTo(legLeftX + 0.5, 9.4 + bob)
  vg.moveTo(legRightX + 0.5, 7.2 + bob)
  vg.lineTo(legRightX + 3.9, 9.4 + bob)
  vg.moveTo(legRightX + 3.9, 7.2 + bob)
  vg.lineTo(legRightX + 0.5, 9.4 + bob)
  vg.stroke()

  -- Left Tabi boot
  vg.setFillColor(bootsCol)
  vg.fillRect(legLeftX - 1.2, 12.0 + bob, 5.8, 3.2)
  vg.setFillColor(silverPlate)
  vg.fillRect(legLeftX - 1.6, 13.8 + bob, 1.4, 1.4)
  vg.setFillColor(silverGlint)
  vg.fillRect(legLeftX - 1.2, 14.0 + bob, 0.6, 0.6)
  vg.setFillColor(bootsDark)
  vg.fillRect(legLeftX + 2.6, 14.2 + bob, 0.8, 1.0)

  -- Right Tabi boot
  vg.setFillColor(bootsCol)
  vg.fillRect(legRightX - 0.2, 12.0 + bob, 5.6, 3.2)
  vg.setFillColor(silverPlate)
  vg.fillRect(legRightX - 0.6, 13.8 + bob, 1.4, 1.4)
  vg.setFillColor(silverGlint)
  vg.fillRect(legRightX - 0.2, 14.0 + bob, 0.6, 0.6)
  vg.setFillColor(bootsDark)
  vg.fillRect(legRightX + 3.6, 14.2 + bob, 0.8, 1.0)

  -- 4. Athletic V-Taper leather jerkin & 3 beveled obsidian lamellae
  vg.setFillGradient(mat.skinGradient(-7, bob, 14, 6, leatherDark, leatherMid, "#435060"))
  vg.beginPath()
  vg.moveTo(-7.2, -3.5 + bob)
  vg.lineTo(6.8, -3.5 + bob)
  vg.lineTo(4.6, 5.8 + bob)
  vg.lineTo(-5.2, 5.8 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(leatherDark)
  vg.beginPath()
  vg.moveTo(-7.2, -3.5 + bob)
  vg.lineTo(-3.2, -3.5 + bob)
  vg.lineTo(-2.8, 5.8 + bob)
  vg.lineTo(-5.2, 5.8 + bob)
  vg.closePath()
  vg.fill()

  mat.skinLine({ { 6.8, -3.5 + bob }, { 4.6, 5.8 + bob } }, leatherEdgeWear, 0.6)

  local chevrons = {
    { y = -2.2, h = 2.2, wLeft = 5.0, wRight = 4.2, apexX = 0.6, indent = 0.8 },
    { y =  0.2, h = 2.2, wLeft = 4.6, wRight = 3.8, apexX = 0.5, indent = 0.7 },
    { y =  2.6, h = 2.2, wLeft = 4.0, wRight = 3.4, apexX = 0.4, indent = 0.6 }
  }
  for _, chv in ipairs(chevrons) do
    vg.setFillGradient(mat.skinGradient(-5, chv.y + bob, 10, 1.5, "#11121e", obsidianMetal, "#536477"))
    vg.beginPath()
    vg.moveTo(chv.apexX - chv.wLeft, chv.y + bob)
    vg.lineTo(chv.apexX, chv.y + chv.indent + bob)
    vg.lineTo(chv.apexX + chv.wRight, chv.y + bob)
    vg.lineTo(chv.apexX + chv.wRight, chv.y + chv.h + bob)
    vg.lineTo(chv.apexX, chv.y + chv.indent + chv.h + bob)
    vg.lineTo(chv.apexX - chv.wLeft, chv.y + chv.h + bob)
    vg.closePath()
    vg.fill()

    vg.setFillColor("rgba(10, 7, 19, 0.45)")
    vg.beginPath()
    vg.moveTo(chv.apexX - chv.wLeft, chv.y + bob)
    vg.lineTo(chv.apexX, chv.y + chv.indent + bob)
    vg.lineTo(chv.apexX, chv.y + chv.indent + chv.h + bob)
    vg.lineTo(chv.apexX - chv.wLeft, chv.y + chv.h + bob)
    vg.closePath()
    vg.fill()

    mat.skinLine({
      { chv.apexX - chv.wLeft, chv.y + bob },
      { chv.apexX, chv.y + chv.indent + bob },
      { chv.apexX + chv.wRight, chv.y + bob }
    }, silverPlate, 0.8)
    mat.skinLine({
      { chv.apexX, chv.y + chv.indent + bob },
      { chv.apexX + chv.wRight, chv.y + bob }
    }, silverHigh, 0.8)

    vg.setFillColor(silverGlint)
    vg.fillRect(chv.apexX - 0.4, chv.y + chv.indent + bob - 0.4, 0.8, 0.8)
  end

  if isDetailed then
    for _, side in ipairs({ -1, 1 }) do
      for seam = 0, 4 do
        mat.skinLine({
          { side * (6.2 - seam * 0.18), -0.8 + bob + seam * 1.05 },
          { side * (5.8 - seam * 0.18), -0.6 + bob + seam * 1.05 }
        }, "#91a0b3", 0.3)
      end
    end
  end

  mat.skinLine({ { 0.5, -2.6 + bob }, { 0.5, 4.6 + bob } }, gemPurple, 1.0)

  -- 5. Tactical belt, spectral essence flask, 2 kunais & smoke bomb pouch
  vg.setFillColor(leatherDark)
  vg.fillRect(-7.2, 4.8 + bob, 12.8, 2.6)
  vg.setFillColor(leatherLight)
  vg.fillRect(-7.2, 5.2 + bob, 12.8, 0.6)

  vg.setFillColor(silverPlate)
  vg.fillRect(-2.5, 4.5 + bob, 4.6, 3.2)
  vg.setFillColor(silverHigh)
  vg.fillRect(-2.0, 5.0 + bob, 3.6, 2.2)
  vg.setFillColor(leatherDark)
  vg.fillRect(-1.0, 5.5 + bob, 1.8, 1.2)

  -- Spectral Essence Flask
  vg.push()
  vg.setFillColor(flaskGlass)
  drawRoundedRectPath(-6.6, 5.0 + bob, 2.8, 4.4, 0.8)
  vg.fill()
  vg.setStrokeColor(silverPlate)
  vg.setLineWidth(0.5)
  vg.stroke()

  local liquidPulse = math_sin(tFrame * 0.15) * 0.4
  vg.setFillColor(flaskLiquid)
  vg.fillRect(-6.2, 6.4 + bob + liquidPulse, 2.0, 2.6 - liquidPulse)
  vg.setFillColor(gemPurpleBright)
  vg.fillRect(-5.4, 7.2 + bob, 0.6, 0.6)
  vg.setFillColor(silverHigh)
  vg.fillRect(-6.2, 4.6 + bob, 2.0, 0.6)
  vg.pop()

  -- Two faceted kunais
  for _, kx in ipairs({ -4.6, -3.2 }) do
    vg.setStrokeColor(kunaiRing)
    vg.setLineWidth(0.7)
    vg.strokeCircle(kx, 5.2 + bob, 0.6)
    vg.setFillColor(kunaiHilt)
    vg.fillRect(kx - 0.3, 5.8 + bob, 0.6, 1.2)
    vg.setFillColor(obsidianMetal)
    vg.fillRect(kx - 0.7, 7.0 + bob, 1.4, 0.4)

    vg.setFillColor(kunaiSteel)
    vg.beginPath()
    vg.moveTo(kx - 0.7, 7.4 + bob)
    vg.lineTo(kx + 0.7, 7.4 + bob)
    vg.lineTo(kx, 10.4 + bob)
    vg.closePath()
    vg.fill()

    vg.setFillColor(kunaiSteelLight)
    vg.beginPath()
    vg.moveTo(kx, 7.4 + bob)
    vg.lineTo(kx + 0.7, 7.4 + bob)
    vg.lineTo(kx, 10.4 + bob)
    vg.closePath()
    vg.fill()
  end

  -- Smoke bomb pouch
  vg.setFillColor(leatherMid)
  vg.fillRect(2.6, 5.0 + bob, 3.4, 3.2)
  vg.setFillColor(leatherLight)
  vg.beginPath()
  vg.moveTo(2.6, 5.0 + bob)
  vg.lineTo(6.0, 5.0 + bob)
  vg.lineTo(4.3, 6.8 + bob)
  vg.closePath()
  vg.fill()
  vg.setFillColor(silverHigh)
  vg.fillRect(4.0, 6.0 + bob, 0.7, 0.7)

  -- 6. Raven Wing Pauldrons & Arms
  for feather = 0, 2 do
    local fx = -7 - feather * 1.9
    local fy = -2 + bob + feather * 0.8
    mat.skinPolygon({
      { fx + 1.4, fy - 2 },
      { fx - 1.8, fy - 1 },
      { fx - 1.5, fy + 3.7 },
      { fx + 0.8, fy + 1 }
    }, "#273040", "#7c8ba4", 0.5)
    mat.skinLine({ { fx, fy - 0.4 }, { fx - 0.5, fy + 2.6 } }, "#b9c3d0", 0.4)
  end

  vg.setFillColor(leatherDark)
  vg.fillRect(-8.4, -1.0 + bob, 2.8, 5.4)
  vg.setFillColor(obsidianMetal)
  vg.fillRect(-8.6, 3.4 + bob, 3.0, 2.4)
  vg.setFillColor(silverHigh)
  vg.fillRect(-8.6, 3.8 + bob, 0.6, 1.6)
  vg.setFillColor(bootsCol)
  vg.fillRect(-8.4, 5.8 + bob, 2.6, 1.2)

  vg.setFillColor(obsidianMetal)
  vg.beginPath()
  vg.moveTo(-6.0, -3.2 + bob)
  vg.lineTo(-9.8, -1.8 + bob)
  vg.lineTo(-8.4, 1.0 + bob)
  vg.lineTo(-5.6, -0.4 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(silverPlate)
  vg.setLineWidth(0.8)
  vg.stroke()

  vg.setFillColor(gemPurple)
  vg.fillCircle(-7.8, -0.8 + bob, 0.9)

  -- Right arm: active slash vs idle guard
  if isAttacking then
    vg.push()
    vg.translate(3.8, -0.5 + bob)
    vg.rotate(0.26)

    vg.setFillColor(leatherMid)
    vg.fillRect(0, -1.6, 6.0, 3.0)
    vg.setFillColor(obsidianMetal)
    vg.fillRect(3.8, -1.8, 3.0, 3.4)
    vg.setFillColor(silverHigh)
    vg.fillRect(4.8, -1.6, 1.0, 3.0)
    vg.setFillColor(bootsCol)
    vg.fillRect(6.2, -1.4, 2.0, 2.6)

    vg.setFillColor(leatherDark)
    vg.fillRect(7.8, -0.8, 2.0, 1.6)
    vg.setFillColor(silverHigh)
    vg.fillRect(9.4, -2.4, 1.0, 4.8)

    vg.setFillColor(bladeEdgeGlow)
    vg.beginPath()
    vg.moveTo(10.4, -2.6)
    vg.lineTo(20.5, -0.5)
    vg.lineTo(10.4, 1.8)
    vg.lineTo(11.2, -0.5)
    vg.closePath()
    vg.fill()

    vg.setFillColor(bladeGlint)
    vg.beginPath()
    vg.moveTo(11.0, -1.2)
    vg.lineTo(18.5, -0.5)
    vg.lineTo(11.0, 0.6)
    vg.closePath()
    vg.fill()

    local slashPulse = math_sin(tFrame * 0.4) * 1.5
    local outerCol = isPhaseActive and "#f3e8ff" or (isPhasing and "rgba(233, 213, 255, 0.9)" or "rgba(168, 85, 247, 0.85)")
    vg.setStrokeColor(outerCol)
    vg.setLineWidth(isPhaseActive and 3.4 or 2.6)
    vg.beginPath()
    vg.arc(7, 0, 13.5 + slashPulse, -math_pi * 0.38, math_pi * 0.38)
    vg.stroke()

    vg.setStrokeColor(isPhaseActive and "#38bdf8" or "#ffffff")
    vg.setLineWidth(isPhaseActive and 1.4 or 1.0)
    vg.beginPath()
    vg.arc(7, 0, 13.5 + slashPulse, -math_pi * 0.22, math_pi * 0.22)
    vg.stroke()

    vg.pop()
  else
    vg.setFillColor(leatherMid)
    vg.fillRect(3.2, -1.0 + bob, 2.8, 5.4)
    vg.setFillColor(obsidianMetal)
    vg.fillRect(3.2, 3.4 + bob, 3.0, 2.4)
    vg.setFillColor(silverHigh)
    vg.fillRect(5.4, 3.8 + bob, 0.6, 1.6)
    vg.setFillColor(bootsCol)
    vg.fillRect(3.2, 5.8 + bob, 2.6, 1.2)
  end

  -- Front pauldron
  vg.setFillColor(obsidianMetal)
  vg.beginPath()
  vg.moveTo(3.5, -3.4 + bob)
  vg.lineTo(8.2, -2.0 + bob)
  vg.lineTo(6.8, 1.4 + bob)
  vg.lineTo(2.8, -0.2 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(silverPlate)
  vg.setLineWidth(0.9)
  vg.stroke()

  mat.skinLine({ { 3.5, -3.4 + bob }, { 8.2, -2.0 + bob } }, silverHigh, 0.8)

  vg.setFillColor(gemPurple)
  vg.fillCircle(5.4, -0.8 + bob, 1.2)
  vg.setFillColor(gemPurpleBright)
  vg.fillRect(4.8, -1.2 + bob, 0.8, 0.8)
  vg.setFillColor("#ffffff")
  vg.fillRect(5.6, -1.4 + bob, 0.5, 0.5)

  -- 7. High draped collar
  vg.setFillColor(cowlFold)
  vg.beginPath()
  vg.moveTo(-6.2, -4.5 + bob)
  vg.quadraticCurveTo(-0.5, -1.8 + bob, 5.8, -3.8 + bob)
  vg.lineTo(4.8, -1.2 + bob)
  vg.quadraticCurveTo(0.2, 1.0 + bob, -4.6, -1.6 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(cowlShadow)
  vg.setLineWidth(0.9)
  vg.stroke()

  vg.setStrokeColor(cowlHigh)
  vg.setLineWidth(0.7)
  vg.beginPath()
  vg.moveTo(-4.0, -2.2 + bob)
  vg.quadraticCurveTo(0.5, -0.4 + bob, 4.8, -2.0 + bob)
  vg.stroke()

  -- 8. Anatomical 3/4 Predator-Beak Cowl & Shadow Cave
  vg.setFillGradient(mat.skinGradient(-8, -16 + bob, 15, 10, cowlShadow, cowlBase, "#50445e"))
  vg.beginPath()
  vg.moveTo(-7.6, -4.2 + bob)
  vg.quadraticCurveTo(-9.6, -11.5 + bob, -6.5, -17.2 + bob)
  vg.quadraticCurveTo(-2.0, -19.6 + bob, 1.8, -18.8 + bob)
  vg.quadraticCurveTo(5.2, -17.8 + bob, 7.2, -13.2 + bob)
  vg.lineTo(5.2, -12.4 + bob)
  vg.quadraticCurveTo(6.6, -7.5 + bob, 5.2, -3.4 + bob)
  vg.lineTo(4.0, -1.8 + bob)
  vg.lineTo(-2.0, -1.8 + bob)
  vg.lineTo(-6.8, -2.2 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(cowlShadow)
  vg.beginPath()
  vg.moveTo(-7.6, -4.2 + bob)
  vg.quadraticCurveTo(-9.6, -11.5 + bob, -6.5, -17.2 + bob)
  vg.lineTo(-3.2, -16.0 + bob)
  vg.quadraticCurveTo(-5.5, -10.5 + bob, -4.5, -3.5 + bob)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(cowlShadow)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(-4.5, -16.5 + bob)
  vg.quadraticCurveTo(-1.0, -13.0 + bob, 0.5, -7.5 + bob)
  vg.stroke()

  vg.setStrokeColor(cowlHigh)
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(-3.5, -18.2 + bob)
  vg.quadraticCurveTo(1.5, -18.6 + bob, 6.8, -13.6 + bob)
  vg.stroke()

  vg.setStrokeColor(rimLightAstral)
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(-7.2, -4.8 + bob)
  vg.quadraticCurveTo(-9.2, -11.5 + bob, -6.2, -17.0 + bob)
  vg.stroke()

  mat.skinLine({ { -5.4, -16.3 + bob }, { -2.6, -17.1 + bob }, { 0.6, -15.3 + bob } }, "#857894", 0.45)
  if isDetailed then
    for stitch = 0, 4 do
      mat.skinLine({
        { -6.8 + stitch * 0.27, -13.8 + bob + stitch * 1.5 },
        { -6.2 + stitch * 0.27, -13.6 + bob + stitch * 1.5 }
      }, "#9c90ad88", 0.3)
    end
  end

  vg.setFillColor(cowlShadow)
  vg.beginPath()
  vg.moveTo(5.8, -12.8 + bob)
  vg.quadraticCurveTo(0.2, -15.5 + bob, -2.8, -10.5 + bob)
  vg.quadraticCurveTo(-1.8, -5.5 + bob, 1.8, -4.2 + bob)
  vg.quadraticCurveTo(4.8, -5.0 + bob, 5.6, -8.5 + bob)
  vg.closePath()
  vg.fill()
  vg.pop()

  -- 9. Obsidian Phantom Half-Mask (high independent opacity during ULT)
  vg.push()
  if isPhaseActive then
    vg.setAlpha(math_max(0.86, 1.0 - phase.phaseIntensity * 0.14))
  end

  vg.setFillGradient(mat.skinGradient(-1, -9 + bob, 6, 4, "#202233", maskFacetLight, "#687c91"))
  vg.beginPath()
  vg.moveTo(1.2, -9.2 + bob)
  vg.lineTo(4.8, -7.0 + bob)
  vg.lineTo(3.2, -5.4 + bob)
  vg.lineTo(-0.8, -7.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(maskBase)
  vg.beginPath()
  vg.moveTo(4.8, -7.0 + bob)
  vg.lineTo(3.6, -3.8 + bob)
  vg.lineTo(0.6, -4.4 + bob)
  vg.lineTo(-1.6, -5.8 + bob)
  vg.lineTo(-0.8, -7.0 + bob)
  vg.lineTo(3.2, -5.4 + bob)
  vg.closePath()
  vg.fill()

  mat.skinLine({ { 1.2, -9.2 + bob }, { 4.8, -7.0 + bob }, { 3.6, -3.8 + bob } }, leatherDark, 0.8)
  mat.skinLine({ { 1.8, -7.8 + bob }, { 3.8, -6.5 + bob }, { 2.4, -5.2 + bob } }, maskSilver, 0.7)

  if isDetailed then
    drawVoidSeal(0.6, -6.1 + bob, 0.85, "#c4d4e3")
  end
  mat.skinGem(3.1, -5.4 + bob, 0.6, "#44345b", "#afa4cd", "#8a97a8")

  vg.setFillColor(maskSilverBright)
  vg.fillRect(4.5, -7.2 + bob, 0.7, 0.7)
  vg.fillRect(3.4, -4.2 + bob, 0.8, 0.8)
  vg.pop()

  -- 10. Spectral Ember Eyes & Smoke Trail (100% alpha readability)
  vg.push()
  if isPhaseActive then
    vg.setAlpha(1.0)
  end

  -- Rear shaded eye
  vg.setFillColor(eyeMist)
  vg.fillEllipse(-1.2, -10.2 + bob, 1.4, 1.0, -0.2)

  vg.setFillColor(eyeGlow)
  vg.beginPath()
  vg.moveTo(-2.0, -9.8 + bob)
  vg.lineTo(-0.6, -10.5 + bob)
  vg.lineTo(-0.8, -10.1 + bob)
  vg.lineTo(-1.8, -9.4 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(eyeGlowCyan)
  vg.fillRect(-1.4, -10.2 + bob, 0.7, 0.7)

  -- Dominant front eye
  vg.setFillColor(eyeMist)
  vg.fillEllipse(3.2, -10.2 + bob, 3.2, 2.2, 0.15)

  vg.setFillColor(eyeMistCyan)
  vg.fillEllipse(3.4, -10.1 + bob, 2.0, 1.3, 0.12)

  vg.setFillColor(eyeGlow)
  vg.beginPath()
  vg.moveTo(1.4, -10.8 + bob)
  vg.lineTo(4.8, -9.6 + bob)
  vg.lineTo(4.4, -9.0 + bob)
  vg.lineTo(1.8, -10.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(eyeGlowCyan)
  vg.beginPath()
  vg.moveTo(1.8, -10.5 + bob)
  vg.lineTo(4.2, -9.6 + bob)
  vg.lineTo(3.8, -9.2 + bob)
  vg.lineTo(2.0, -9.9 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(eyeCore)
  vg.beginPath()
  vg.moveTo(2.2, -10.4 + bob)
  vg.lineTo(3.8, -9.7 + bob)
  vg.lineTo(3.4, -9.4 + bob)
  vg.lineTo(2.4, -10.0 + bob)
  vg.closePath()
  vg.fill()

  -- Waving backward smoke ribbon
  local smokeSway = math_sin(tFrame * 0.16) * 1.5
  local smokeSway2 = math_cos(tFrame * 0.2) * 1.2

  vg.setStrokeColor(eyeMist)
  vg.setLineWidth(1.4)
  vg.beginPath()
  vg.moveTo(3.6, -9.6 + bob)
  vg.quadraticCurveTo(0.0, -11.5 + bob + smokeSway, -5.5, -13.0 + bob - smokeSway * 0.6)
  vg.quadraticCurveTo(-8.5, -14.2 + bob, -12.5, -15.5 + bob + smokeSway2)
  vg.stroke()

  vg.setStrokeColor(eyeMistCyan)
  vg.setLineWidth(0.8)
  vg.beginPath()
  vg.moveTo(3.2, -9.8 + bob)
  vg.quadraticCurveTo(0.2, -11.2 + bob + smokeSway * 0.7, -4.8, -12.5 + bob - smokeSway * 0.4)
  vg.stroke()

  local spkProg = ((tFrame * 0.35) % 8) / 8
  local spkX = -3.0 - spkProg * 9.0
  local spkY = -11.5 + bob - spkProg * 4.5 + math_sin(tFrame * 0.2) * 1.2
  vg.setFillColor((spkProg < 0.5) and vacuumCyanBright or gemPurpleBright)
  vg.fillRect(spkX, spkY, 1.1, 1.1)
  vg.pop()

  -- 11. Cold Vacuum Breath Puff
  local breathCycle = (tFrame * 0.075) % 1
  if breathCycle < 0.45 then
    local bProg = breathCycle / 0.45
    local bAlpha = (1 - bProg) * (isPhasing and 0.70 or 0.40)
    vg.setFillColor({ 216 / 255, 180 / 255, 254 / 255, bAlpha })
    vg.fillCircle(4.8 + bProg * 5.2, -6.2 + bob - bProg * 2.2, 0.8 + bProg * 1.8)

    vg.setFillColor({ 186 / 255, 230 / 255, 253 / 255, bAlpha * 0.8 })
    vg.fillCircle(4.6 + bProg * 4.0, -6.2 + bob - bProg * 1.8, 0.5 + bProg * 1.1)
  end
end

return M
