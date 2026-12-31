-- Responsive camera, dynamic zoom, screen shake, matchIntro zoom-out, and cinema letterbox.
local mathCore = require("src.core.math")
local vg = require("src.render.vg")
local theme = require("src.ui.theme")

local G_INTRO_VIG = vg.radialGradient(0, 0, 60, 0, 0, 800, {
  { 0.0, { 4 / 255, 6 / 255, 10 / 255, 0 } },
  { 0.5, { 6 / 255, 8 / 255, 14 / 255, 0.3 } },
  { 1.0, { 2 / 255, 3 / 255, 6 / 255, 0.72 } },
})
G_INTRO_VIG.stopsId = nil

local math_min = math.min
local math_max = math.max
local math_floor = math.floor
local math_sin = math.sin
local math_abs = math.abs
local math_random = math.random

local latchedRenderX, latchedRenderY = 0, 0

local cam = {
  x = 0,
  y = 0,
  viewW = 1280,
  viewH = 720,
  baseZoom = 1.25,
  zoom = 1.25,
  camViewW = 1280 / 1.25,
  camViewH = 720 / 1.25,
  combatZoomMult = 1.0,
  screenShake = 0,
  cinematic = {
    isCinematic = false,
    returningToPlayer = false,
    letterboxProgress = 0,
    panX = 0,
    panY = 0,
    bossZoom = 1.25,
    returnOffsetX = 0,
    returnOffsetY = 0,
    returnStartZoom = 1.25,
    returnTimer = 0,
    returnDuration = 28,
    lastCinematicBossId = nil,
  },
  matchIntro = {
    active = false,
    timer = 0,
    duration = 135,
    holdDuration = 25,
    zoomProgress = 0,
    startZoomMult = 2.2,
    skipped = false,
    hudRevealed = false
  }
}

function cam.calculateCameraZoom(w, h)
  local minDim = math_min(w, h)
  if minDim >= 650 then
    return 1.25
  end
  return mathCore.clamp(minDim / 490, 0.70, 1.25)
end

function cam.setZoom(z)
  cam.zoom = math_max(0.4, z)
  cam.camViewW = cam.viewW / cam.zoom
  cam.camViewH = cam.viewH / cam.zoom
end

function cam.resetZoom()
  cam.combatZoomMult = 1.0
  cam.baseZoom = cam.calculateCameraZoom(cam.viewW, cam.viewH)
  cam.setZoom(cam.baseZoom)
end

function cam.updateDimensions(w, h)
  w = math_max(1, tonumber(w) or 1280)
  h = math_max(1, tonumber(h) or 720)
  cam.viewW = w
  cam.viewH = h
  cam.baseZoom = cam.calculateCameraZoom(w, h)
  if not cam.matchIntro.active and not cam.cinematic.isCinematic then
    cam.setZoom(cam.baseZoom * (cam.combatZoomMult or 1.0))
  else
    cam.camViewW = cam.viewW / cam.zoom
    cam.camViewH = cam.viewH / cam.zoom
  end
end

function cam.triggerShake(intensity)
  if intensity and intensity > cam.screenShake then
    cam.screenShake = intensity
  end
end

function cam.resetShake()
  cam.screenShake = 0
end

function cam.decayShake(dt60)
  if cam.screenShake > 0 then
    cam.screenShake = math_max(0, cam.screenShake - 0.7 * dt60)
  end
end

function cam.startMatchIntro(player)
  cam.resetShake()
  cam.baseZoom = cam.calculateCameraZoom(cam.viewW, cam.viewH)
  local mi = cam.matchIntro
  mi.active = true
  mi.timer = 0
  mi.duration = 135
  mi.holdDuration = 25
  mi.zoomProgress = 0
  mi.skipped = false
  mi.hudRevealed = false
  cam.cinematic.isCinematic = true
  cam.cinematic.returningToPlayer = false
  cam.cinematic.letterboxProgress = 1.0
  cam.cinematic.returnTimer = 0
  cam.cinematic.returnOffsetX = 0
  cam.cinematic.returnOffsetY = 0
  cam.cinematic.lastCinematicBossId = nil
  cam.setZoom(cam.baseZoom * mi.startZoomMult)
  if player then
    cam.x = player.x - cam.camViewW * 0.5
    cam.y = player.y - cam.camViewH * 0.5
  end
end

function cam.endMatchIntro()
  local mi = cam.matchIntro
  mi.active = false
  mi.zoomProgress = 1.0
  mi.skipped = false
  mi.hudRevealed = false
  cam.cinematic.isCinematic = false
  cam.cinematic.returningToPlayer = false
  cam.cinematic.letterboxProgress = 0
  cam.cinematic.returnTimer = 0
  cam.cinematic.returnOffsetX = 0
  cam.cinematic.returnOffsetY = 0
  cam.cinematic.lastCinematicBossId = nil
  cam.resetZoom()
end

function cam.skipMatchIntro()
  local mi = cam.matchIntro
  if not mi.active or mi.skipped then return end
  mi.skipped = true
  if mi.timer < mi.holdDuration then
    mi.timer = mi.holdDuration
  end
end

-- Returns true if matchIntro consumed this tick (world gameplay remains paused during intro)
function cam.updateMatchIntro(dt60, player, inputX, inputY)
  local mi = cam.matchIntro
  if not mi.active then return false end

  if math_abs(inputX or 0) > 0.08 or math_abs(inputY or 0) > 0.08 then
    cam.skipMatchIntro()
  end

  mi.timer = mi.timer + (mi.skipped and dt60 * 3.5 or dt60)
  cam.decayShake(dt60)

  local zoomPhase = math_max(1, mi.duration - mi.holdDuration)
  local elapsedZoom = math_max(0, mi.timer - mi.holdDuration)
  local rawProgress = math_min(1.0, elapsedZoom / zoomPhase)
  local easedProgress = rawProgress * rawProgress * (3 - 2 * rawProgress)
  mi.zoomProgress = easedProgress

  local startZoom = cam.baseZoom * mi.startZoomMult
  local curZoom = startZoom + (cam.baseZoom - startZoom) * easedProgress
  cam.setZoom(curZoom)

  if player then
    cam.x = player.x - cam.camViewW * 0.5
    cam.y = player.y - cam.camViewH * 0.5
  end

  local targetLetterbox = rawProgress < 0.60 and 1.0 or math_max(0, 1.0 - (rawProgress - 0.60) / 0.40)
  cam.cinematic.letterboxProgress = cam.cinematic.letterboxProgress +
    (targetLetterbox - cam.cinematic.letterboxProgress) * (1 - (1 - 0.08) ^ dt60)

  if rawProgress >= 0.65 and not mi.hudRevealed then
    mi.hudRevealed = true
  end

  if mi.timer >= mi.duration then
    cam.endMatchIntro()
    return false
  end
  return true
end

function cam.getMatchIntroHudAlpha()
  local mi = cam.matchIntro
  if not mi.active then return 1.0 end
  local raw = math_min(1.0, math_max(0, (mi.timer or 0) - (mi.holdDuration or 25)) / math_max(1, (mi.duration or 135) - (mi.holdDuration or 25)))
  if raw < 0.65 then return 0.0 end
  return math_min(1.0, (raw - 0.65) / 0.35)
end

function cam.getBossIntroHudAlpha(world)
  local boss = world and world.currentBoss
  local isB1Intro = (boss ~= nil and not boss.dead and boss.bossId == 1 and boss.actionState == "SPAWN_INTRO")
  local isB1Return = (cam.cinematic.returningToPlayer == true and cam.cinematic.lastCinematicBossId == 1)
  if not isB1Intro and not isB1Return then
    return 1.0
  end
  local lb = math_min(1.0, math_max(0.0, cam.cinematic.letterboxProgress or 0))
  if isB1Intro and lb >= 0.65 then
    return 0.0
  end
  local t = math_min(1.0, math_max(0.0, lb / 0.65))
  return 1.0 - t * t * (3 - 2 * t)
end

function cam.followTarget(tx, ty)
  cam.x = tx - cam.camViewW * 0.5
  cam.y = ty - cam.camViewH * 0.5
end

local abyssSovereignIntroDeath = require("src.render.bosses.abyssSovereignIntroDeath")
local abyssalMonolithIntro = require("src.render.bosses.abyssalMonolithIntro")
local vampireLordIntro = require("src.render.bosses.vampireLordIntro")
local apophisIntro = require("src.render.bosses.apophisIntro")

-- Smooth boss SPAWN_INTRO / DEATH_COLLAPSE camera framing + graceful ease-back to player
function cam.updateBossChoreography(dt60, world, player, qaScene)
  if qaScene == "phase1_abyss" then
    cam.followTarget(40, 20)
    return
  elseif qaScene == "phase3_boss4_sovereign" or qaScene == "phase3_boss_mobile" then
    cam.followTarget(0, 60)
    return
  elseif qaScene == "v1_boss4_death" then
    cam.cinematic.isCinematic = false
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 0
    cam.cinematic.returnTimer = 0
    cam.cinematic.returnOffsetX = 0
    cam.cinematic.returnOffsetY = 0
    cam.resetZoom()
    cam.followTarget(player and player.x or 0, player and player.y or 0)
    return
  elseif qaScene == "v1_boss5_apophis_death" then
    cam.cinematic.isCinematic = false
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 0
    cam.cinematic.returnTimer = 0
    cam.cinematic.returnOffsetX = 0
    cam.cinematic.returnOffsetY = 0
    cam.combatZoomMult = 1.0
    local isPortrait = cam.viewH > cam.viewW
    cam.setZoom(cam.baseZoom * (isPortrait and 0.84 or 1.00))
    local b = world and world.currentBoss
    local fx = (player and player.x or 0) * 0.34 + (b and b.x or 0) * 0.66 + (isPortrait and 68 or 64)
    local fy = (player and player.y or 0) * 0.42 + (b and b.y or 0) * 0.58 - 8
    cam.followTarget(fx, fy)
    return
  end

  if world and world.phaseCinematic then
    return
  end

  local boss = world and world.currentBoss
  local st = boss and boss.actionState or nil
  local inBossCine = (boss ~= nil) and (st == "SPAWN_INTRO" or st == "DEATH_COLLAPSE")
  local px = player and player.x or 0
  local py = player and player.y or 0

  if inBossCine then
    if not cam.cinematic.isCinematic or cam.cinematic.returningToPlayer then
      cam.cinematic.panX = cam.x + cam.camViewW * 0.5
      cam.cinematic.panY = cam.y + cam.camViewH * 0.5
      cam.cinematic.bossZoom = cam.zoom
    end
    cam.cinematic.isCinematic = true
    cam.cinematic.returningToPlayer = false
    cam.cinematic.returnTimer = 0
    cam.cinematic.returnOffsetX = 0
    cam.cinematic.returnOffsetY = 0
    if st == "SPAWN_INTRO" then
      cam.cinematic.lastCinematicBossId = boss.bossId
    end
    cam.cinematic.letterboxProgress = math_min(1, cam.cinematic.letterboxProgress + 0.05 * dt60)

    local targetZoom = cam.baseZoom
    local focusX, focusY = boss.x, boss.y
    local panDecay = 0.93
    if st == "DEATH_COLLAPSE" then
      local prog = boss.defeatProgress or boss.deathProgress
        or (boss.collapseTimer and math_min(1, boss.collapseTimer / math_max(1, boss.collapseMax or 540)))
        or math_min(1, 1 - (boss.defeatTimer or 540) / math_max(1, boss.defeatMaxTimer or 540))
      if boss.bossId == 1 then
        local isPortrait = cam.viewH > cam.viewW
        local zStart = isPortrait and 0.96 or 1.00
        local zPeak  = isPortrait and 1.04 or 1.12
        local zWide  = isPortrait and 0.82 or 0.86
        if prog < 0.25 then
          local u = prog / 0.25
          u = u * u * (3 - 2 * u)
          targetZoom = cam.baseZoom * (zStart + (zPeak - zStart) * u)
        else
          local u = math_min(1, (prog - 0.25) / 0.75)
          u = u * u * (3 - 2 * u)
          targetZoom = cam.baseZoom * (zPeak + (zWide - zPeak) * u)
        end
      elseif boss.bossId == 2 then
        local isPortrait = cam.viewH > cam.viewW
        local zStart = isPortrait and 0.94 or 1.00
        local zPeak  = isPortrait and 1.00 or 1.08
        local zWide  = isPortrait and 0.82 or 0.88
        local zEnd   = isPortrait and 0.94 or 0.98
        local zMult, bodyW
        if prog < 0.22 then
          local u = math_min(1, math_max(0, prog / 0.22))
          u = u * u * (3 - 2 * u)
          zMult = zStart + (zPeak - zStart) * u
          bodyW = 1.0
        elseif prog < 0.55 then
          local u = math_min(1, math_max(0, (prog - 0.22) / 0.33))
          u = u * u * (3 - 2 * u)
          zMult = zPeak + (zWide - zPeak) * u
          bodyW = 1.0
        else
          local u = math_min(1, math_max(0, (prog - 0.55) / 0.45))
          u = u * u * (3 - 2 * u)
          zMult = zWide + (zEnd - zWide) * u
          bodyW = 1.0 - 0.22 * u
        end
        focusX = boss.x * bodyW + px * (1 - bodyW)
        focusY = (boss.y - 10) * bodyW + py * (1 - bodyW)
        targetZoom = cam.baseZoom * zMult
      elseif boss.bossId == 3 then
        local isPortrait = cam.viewH > cam.viewW
        local zStart = isPortrait and 0.94 or 1.00
        local zPeak  = isPortrait and 1.02 or 1.08
        local zWide  = isPortrait and 0.84 or 0.90
        local zEnd   = isPortrait and 0.94 or 0.98
        local zMult, bodyW
        if prog < 0.25 then
          local u = math_min(1, math_max(0, prog / 0.25))
          u = u * u * (3 - 2 * u)
          zMult = zStart + (zPeak - zStart) * u
          bodyW = 1.0
        elseif prog < 0.55 then
          local u = math_min(1, math_max(0, (prog - 0.25) / 0.30))
          u = u * u * (3 - 2 * u)
          zMult = zPeak + (zWide - zPeak) * u
          bodyW = 1.0
        elseif prog < 0.82 then
          local u = math_min(1, math_max(0, (prog - 0.55) / 0.27))
          u = u * u * (3 - 2 * u)
          zMult = zWide
          bodyW = 1.0 - 0.14 * u
        else
          local u = math_min(1, math_max(0, (prog - 0.82) / 0.18))
          u = u * u * (3 - 2 * u)
          zMult = zWide + (zEnd - zWide) * u
          bodyW = 0.86 - 0.30 * u
        end
        focusX = boss.x * bodyW + px * (1 - bodyW)
        focusY = (boss.y - 24) * bodyW + py * (1 - bodyW)
        targetZoom = cam.baseZoom * zMult
      elseif boss.bossId == 5 then
        local segs = boss.segments
        local bodyX, bodyY = boss.x or 0, boss.y or 0
        if segs and segs[1] and segs[7] then
          bodyX = (segs[1].x + segs[7].x) * 0.5
          bodyY = (segs[1].y + segs[7].y) * 0.5 - (segs[1].z or 0) * 0.30
        end
        local isPortrait = cam.viewH > cam.viewW
        local z1Start = isPortrait and 0.90 or 1.00
        local z1Peak  = isPortrait and 0.96 or 1.08
        local zWide   = isPortrait and 0.80 or 0.88
        local zEnd    = isPortrait and 0.92 or 0.98
        local zMult, bodyW
        if prog < 0.215 then
          local u = math_min(1, math_max(0, prog / 0.215))
          u = u * u * (3 - 2 * u)
          zMult = z1Start + (z1Peak - z1Start) * u
          bodyW = 1.0
        elseif prog < 0.477 then
          local u = math_min(1, math_max(0, (prog - 0.215) / 0.262))
          u = u * u * (3 - 2 * u)
          zMult = z1Peak + (zWide - z1Peak) * u
          bodyW = 1.0 - 0.30 * u
        elseif prog < 0.738 then
          local u = math_min(1, math_max(0, (prog - 0.477) / 0.261))
          u = u * u * (3 - 2 * u)
          zMult = zWide
          bodyW = 0.70 - 0.20 * u
        else
          local u = math_min(1, math_max(0, (prog - 0.738) / 0.262))
          u = u * u * (3 - 2 * u)
          zMult = zWide + (zEnd - zWide) * u
          bodyW = 0.50 - 0.15 * u
        end
        focusX = bodyX * bodyW + px * (1 - bodyW)
        focusY = bodyY * bodyW + py * (1 - bodyW)
        targetZoom = cam.baseZoom * zMult
      else
        targetZoom = cam.baseZoom * (1.40 + 0.35 * math_sin(math_min(1.0, prog * 1.25) * math.pi * 0.5))
      end
    elseif boss.bossId == 1 and st == "SPAWN_INTRO" then
      local fZoom, fX, fY = vampireLordIntro.getIntroFraming(boss, cam.baseZoom, cam.viewW, cam.viewH, player)
      targetZoom = fZoom
      focusX = fX
      focusY = fY
    elseif boss.bossId == 2 and st == "SPAWN_INTRO" then
      local fZoom, fX, fY = abyssalMonolithIntro.getIntroFraming(boss, cam.baseZoom, cam.viewW, cam.viewH)
      targetZoom = fZoom
      focusX = fX
      focusY = fY
    elseif boss.bossId == 3 and st == "SPAWN_INTRO" then
      local isPortrait = cam.viewH > cam.viewW
      local prog = math_min(1, math_max(0, 1 - (boss.introTimer or 0) / math_max(1, boss.introDuration or 360)))
      local zA = isPortrait and 0.90 or 0.92
      local zB = isPortrait and 0.96 or 0.88
      local zC = isPortrait and 0.92 or 0.86
      local zMult
      if prog < 0.50 then
        local u = prog / 0.50; u = u * u * (3 - 2 * u)
        zMult = zA + (zB - zA) * u
      else
        local u = math_min(1, (prog - 0.50) / 0.50); u = u * u * (3 - 2 * u)
        zMult = zB + (zC - zB) * u
      end
      targetZoom = cam.baseZoom * zMult
      focusY = boss.y - (isPortrait and (18 + 14 * prog) or (42 + 18 * prog))
    elseif boss.bossId == 5 and st == "SPAWN_INTRO" then
      local fZoom, fX, fY, customDecay = apophisIntro.getIntroFraming(boss, cam.baseZoom, cam.viewW, cam.viewH, player)
      targetZoom = fZoom
      focusX = fX
      focusY = fY
      if customDecay then panDecay = customDecay end
    elseif boss.bossId == 4 and st == "SPAWN_INTRO" then
      local prog = math_min(1, math_max(0, 1 - (boss.introTimer or 0) / math_max(1, boss.introDuration or 560)))
      local fZoom, fY = abyssSovereignIntroDeath.getIntroFraming(cam.viewW, cam.viewH, boss.radius or 52, cam.baseZoom, prog)
      targetZoom = fZoom
      focusY = boss.y + cam.camViewH * (0.5 - fY)
    end
    cam.cinematic.bossZoom = cam.cinematic.bossZoom + (targetZoom - cam.cinematic.bossZoom) * (1 - 0.92 ^ dt60)
    cam.setZoom(cam.cinematic.bossZoom)

    local lerp = 1 - panDecay ^ dt60
    cam.cinematic.panX = cam.cinematic.panX + (focusX - cam.cinematic.panX) * lerp
    cam.cinematic.panY = cam.cinematic.panY + (focusY - cam.cinematic.panY) * lerp
    cam.followTarget(cam.cinematic.panX, cam.cinematic.panY)
  elseif cam.cinematic.isCinematic and not cam.matchIntro.active then
    if not cam.cinematic.returningToPlayer then
      local curCx = cam.x + cam.camViewW * 0.5
      local curCy = cam.y + cam.camViewH * 0.5
      cam.cinematic.returnOffsetX = curCx - px
      cam.cinematic.returnOffsetY = curCy - py
      cam.cinematic.returnStartZoom = cam.zoom
      cam.cinematic.returnTimer = 0
      cam.cinematic.returningToPlayer = true
    end
    cam.cinematic.returnTimer = (cam.cinematic.returnTimer or 0) + dt60
    local dur = math_max(1, cam.cinematic.returnDuration or 28)
    local t = math_min(1, cam.cinematic.returnTimer / dur)
    local rem = (1 - t) * (1 - t) * (1 - t)
    local curX = px + (cam.cinematic.returnOffsetX or 0) * rem
    local curY = py + (cam.cinematic.returnOffsetY or 0) * rem
    local curZ = cam.baseZoom + ((cam.cinematic.returnStartZoom or cam.baseZoom) - cam.baseZoom) * rem
    cam.cinematic.panX = curX
    cam.cinematic.panY = curY
    cam.cinematic.bossZoom = curZ
    cam.setZoom(curZ)
    cam.followTarget(curX, curY)
    cam.cinematic.letterboxProgress = math_max(0, cam.cinematic.letterboxProgress - 0.08 * dt60)
    if t >= 1 then
      cam.cinematic.isCinematic = false
      cam.cinematic.returningToPlayer = false
      cam.cinematic.letterboxProgress = 0
      cam.cinematic.returnTimer = 0
      cam.cinematic.returnOffsetX = 0
      cam.cinematic.returnOffsetY = 0
      cam.cinematic.panX = px
      cam.cinematic.panY = py
      cam.cinematic.bossZoom = cam.baseZoom
      cam.cinematic.lastCinematicBossId = nil
      cam.resetZoom()
      cam.followTarget(px, py)
    end
  else
    if cam.cinematic.letterboxProgress > 0 then
      cam.cinematic.letterboxProgress = math_max(0, cam.cinematic.letterboxProgress - 0.08 * dt60)
    end
    local targetZoomMult = 1.0
    if boss ~= nil and boss.bossId == 5 and not boss.dead and (boss.hp or 0) > 0 then
      local isPortrait = cam.viewH > cam.viewW
      if (boss.desertCataclysm and boss.desertCataclysm.active)
        or st == "CATACLYSM_WINDUP" or st == "CATACLYSM_BREACH_WINDUP"
        or st == "CATACLYSM_BREACH_STRIKE" or st == "CATACLYSM_DIVE"
        or st == "CATACLYSM_BURROW_REPOSITION" or st == "CATACLYSM_LEAP" then
        targetZoomMult = isPortrait and 0.78 or 0.84
      elseif st == "RING_WINDUP" or st == "SERPENT_RING" then
        targetZoomMult = isPortrait and 0.82 or 0.88
      end
    end
    local curMult = cam.combatZoomMult or 1.0
    if dt60 and dt60 > 0 then
      curMult = curMult + (targetZoomMult - curMult) * (1 - 0.94 ^ dt60)
      if math_abs(curMult - targetZoomMult) < 0.001 then curMult = targetZoomMult end
    else
      curMult = targetZoomMult
    end
    cam.combatZoomMult = curMult
    cam.setZoom(cam.baseZoom * curMult)
    cam.cinematic.panX = px
    cam.cinematic.panY = py
    cam.cinematic.bossZoom = cam.zoom
    cam.followTarget(px, py)
  end
end

function cam.getRenderOffset()
  local shakeX = cam.screenShake > 0 and (math_random() - 0.5) * cam.screenShake or 0
  local shakeY = cam.screenShake > 0 and (math_random() - 0.5) * cam.screenShake or 0
  local isContinuous = cam.matchIntro.active or cam.cinematic.isCinematic
  if isContinuous then
    return -cam.x + shakeX, -cam.y + shakeY
  end
  return math_floor(-cam.x + shakeX + 0.5), math_floor(-cam.y + shakeY + 0.5)
end

function cam.applyWorldTransform()
  love.graphics.push()
  love.graphics.scale(cam.zoom, cam.zoom)
  local rx, ry = cam.getRenderOffset()
  latchedRenderX, latchedRenderY = rx, ry
  love.graphics.translate(rx, ry)
end

function cam.getLatchedRenderOffset()
  return latchedRenderX, latchedRenderY
end

function cam.applyLatchedWorldTransform()
  love.graphics.push()
  love.graphics.scale(cam.zoom, cam.zoom)
  love.graphics.translate(latchedRenderX, latchedRenderY)
end

function cam.popWorldTransform()
  love.graphics.pop()
end

function cam.screenToWorld(sx, sy)
  return cam.x + sx / cam.zoom, cam.y + sy / cam.zoom
end

function cam.worldToScreen(wx, wy)
  return (wx - cam.x) * cam.zoom, (wy - cam.y) * cam.zoom
end

function cam.drawMatchIntroOverlay(fonts, i18n, charDef, heroKey, arenaKey, tFrame)
  local mi = cam.matchIntro
  if not mi.active then return end

  local viewW, viewH = cam.viewW, cam.viewH
  local progress = mi.zoomProgress or 0
  local timer = mi.timer or 0

  -- 1. Radial theatrical vignette focusing on hero
  local vignetteAlpha = math_max(0, (1 - progress) * 0.72)
  if vignetteAlpha > 0.01 then
    local cx, cy = viewW * 0.5, viewH * 0.5
    local maxDim = math_max(viewW, viewH)
    G_INTRO_VIG.x0, G_INTRO_VIG.y0, G_INTRO_VIG.r0 = cx, cy, math_max(60, maxDim * 0.12)
    G_INTRO_VIG.x1, G_INTRO_VIG.y1, G_INTRO_VIG.r1 = cx, cy, maxDim * 0.68
    G_INTRO_VIG.colors[2][4] = vignetteAlpha * 0.42
    G_INTRO_VIG.colors[3][4] = vignetteAlpha
    vg.push()
    vg.setIdentity()
    vg.setFillGradient(G_INTRO_VIG)
    vg.fillRect(0, 0, viewW, viewH)
    vg.setFillGradient(nil)
    vg.pop()
  end

  -- 2. Gothic presentation card (Arena + Hero)
  local textAlpha = 0
  if timer < 22 then
    textAlpha = timer / 22
  elseif progress < 0.65 then
    textAlpha = 1.0
  elseif progress < 0.95 then
    textAlpha = math_max(0, (0.95 - progress) / 0.30)
  end

  if textAlpha > 0.01 then
    local isCompactH = viewH < 520
    local driftY = progress * 12
    local baseY = math_floor(viewH * (isCompactH and 0.76 or 0.73)) + driftY
    local maxHeaderW = math_max(160, viewW - 28)

    local arenaLabel = string.upper("— " .. i18n.t("match.arena." .. (arenaKey or "CEMETERY")) .. " —")
    local arenaSz = isCompactH and 10.5 or 12
    local arenaFont = theme.font("cinzel", arenaSz, 700)
    while arenaFont:getWidth(arenaLabel) > maxHeaderW and arenaSz > 8 do
      arenaSz = arenaSz - 0.5
      arenaFont = theme.font("cinzel", arenaSz, 700)
    end
    love.graphics.setFont(arenaFont)
    local arenaY = baseY - (isCompactH and 24 or 30) - arenaFont:getHeight() * 0.5
    love.graphics.setColor(0, 0, 0, 0.9 * textAlpha)
    love.graphics.printf(arenaLabel, 15, arenaY + 1, maxHeaderW, "center")
    love.graphics.setColor(241 / 255, 196 / 255, 15 / 255, textAlpha)
    love.graphics.printf(arenaLabel, 14, arenaY, maxHeaderW, "center")

    local heroName = string.upper((charDef and charDef.name) or "SIR ROLAND")
    local heroSz = isCompactH and 20 or 26
    local heroFont = theme.font("deco", heroSz, 900)
    while heroFont:getWidth(heroName) > maxHeaderW and heroSz > 13 do
      heroSz = heroSz - 1
      heroFont = theme.font("deco", heroSz, 900)
    end
    love.graphics.setFont(heroFont)
    local heroOffY = -heroFont:getHeight() * 0.5
    love.graphics.setColor(0, 0, 0, 0.95 * textAlpha)
    love.graphics.printf(heroName, 15.5, baseY + heroOffY + 1.5, maxHeaderW, "center")
    love.graphics.setColor(241 / 255, 196 / 255, 15 / 255, 0.35 * textAlpha)
    love.graphics.printf(heroName, 14, baseY + heroOffY + 1, maxHeaderW, "center")
    love.graphics.setColor(1, 1, 1, textAlpha)
    love.graphics.printf(heroName, 14, baseY + heroOffY, maxHeaderW, "center")

    local heroSubtitle = i18n.t("heroes." .. (heroKey or "KNIGHT") .. ".title")
    local subSz = isCompactH and 10.5 or 12
    local subFont = theme.font("italic", subSz, 400)
    while subFont:getWidth(heroSubtitle) > maxHeaderW and subSz > 8 do
      subSz = subSz - 0.5
      subFont = theme.font("italic", subSz, 400)
    end
    love.graphics.setFont(subFont)
    local subY = baseY + (isCompactH and 21 or 26) - subFont:getHeight() * 0.5
    love.graphics.setColor(0, 0, 0, 0.85 * textAlpha)
    love.graphics.printf(heroSubtitle, 15, subY + 1, maxHeaderW, "center")
    love.graphics.setColor(223 / 255, 228 / 255, 234 / 255, textAlpha)
    love.graphics.printf(heroSubtitle, 14, subY, maxHeaderW, "center")

    if timer > 25 and progress < 0.60 then
      local hintPulse = 0.35 + math_sin((tFrame or 0) * 0.08) * 0.25
      love.graphics.setFont(fonts.outfit10)
      love.graphics.setColor(223 / 255, 228 / 255, 234 / 255, hintPulse * textAlpha)
      love.graphics.printf(i18n.t("match.canvas.start"), 14, baseY + (isCompactH and 40 or 48) - fonts.outfit10:getHeight() * 0.5, maxHeaderW, "center")
    end
  end
end

function cam.drawLetterbox()
  local p = cam.cinematic.letterboxProgress
  if p <= 0.005 then return end
  local viewW, viewH = cam.viewW, cam.viewH
  local barH = math_floor(viewH * 0.11 * p)
  if barH <= 0 then return end

  love.graphics.setColor(0, 0, 0, 1)
  love.graphics.rectangle("fill", 0, 0, viewW, barH)
  love.graphics.rectangle("fill", 0, viewH - barH, viewW, barH)

  love.graphics.setColor(241 / 255, 196 / 255, 15 / 255, 0.65 * p)
  love.graphics.setLineWidth(1.5)
  love.graphics.line(0, barH, viewW, barH)
  love.graphics.line(0, viewH - barH, viewW, viewH - barH)
end

return cam
