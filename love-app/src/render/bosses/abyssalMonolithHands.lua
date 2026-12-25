-- Boss 2: Ignis Lithos, o Monólito Abissal — Floating Articulated Porcelain Hands (Fase 4)
-- Zero-GC module: detached ivory porcelain wrist cuffs with dark mechanical openings,
-- faceted palms, 5 multi-phalanx articulated fingers with dark ball-joints, and lacquered
-- orange glowing claw tips. Zero arms, forearms, elbows, or pauldrons.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.abyssalMonolithMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt
local max = math.max
local min = math.min
local PI = math.pi
local TAU = PI * 2

local SHARED = mats.SHARED
local clamp01 = mats.clamp01
local setRad = mats.setRad
local selectPalette = mats.selectPalette
local tracePolyN = mats.tracePolyN
local drawPorcelainSegment = mats.drawPorcelainSegment

-- Pre-allocated scratch buffers (zero per-frame alloc)
local POLY_HAND = mats.POLY.HAND   -- 12 floats (6 verts, palms)
local POLY_SEG  = mats.POLY.SEG    -- 8 floats (4 verts, cuffs & thumb saddle)
local POLY_QUAD = mats.POLY.QUAD   -- 8 floats (4 verts, bevels & openings)
local POLY_TRI  = mats.POLY.TRI    -- 6 floats (3 verts, bevels & recesses)

-- Pre-allocated fingertip cache (local pose coords for subtle micro-sparks)
local TIP_X = { 0, 0, 0, 0, 0 }
local TIP_Y = { 0, 0, 0, 0, 0 }

-- Pre-allocated per-hand batching buffers (joints, P1/P2 phalanges, claws — zero GC)
local COS5 = { 1.0, 0.309017, -0.809017, -0.809017,  0.309017 }
local SIN5 = { 0.0, 0.951057,  0.587785, -0.587785, -0.951057 }
local JX = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local JY = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local JR = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local jCount = 0

local P1_Q = {}
local P2_Q = {}
for i = 1, 80 do P1_Q[i] = 0; P2_Q[i] = 0 end
local p1Count = 0
local p2Count = 0

local CLAW_Q = {}
for i = 1, 50 do CLAW_Q[i] = 0 end
local CX = { 0,0,0,0,0 }
local CY = { 0,0,0,0,0 }
local CA = { 0,0,0,0,0 }
local CL = { 0,0,0,0,0 }
local CW = { 0,0,0,0,0 }
local CD = { 0,0,0,0,0 }
local CS = { 0,0,0,0,0 }
local cCount = 0

-- Default fallbacks (pose = nil so static callers infer pose from actionState)
M.DEFAULT_GAUNTLETS = {
  left  = { x = -76, y = 30, lift = -4, rot =  0.12, grip = 0.16, heat = 0.28, pose = nil, spread = 0.68, curl = 0.22, palmScale =  1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
  right = { x =  84, y = 22, lift = 10, rot = -0.18, grip = 0.42, heat = 0.36, pose = nil, spread = 0.56, curl = 0.34, palmScale = -1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
}

-- Updated zero-GC intro presets (ready for Fase 5 SPAWN_INTRO hand choreography)
M.GAUNTLETS_RISE = {
  left  = { x = -80, y = 22, lift = 6,  rot = -0.22, grip = 0.28, heat = 0.65, pose = "CHANNEL",   spread = 0.80, curl = 0.18, palmScale = -1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
  right = { x =  80, y = 22, lift = 6,  rot =  0.22, grip = 0.28, heat = 0.65, pose = "CHANNEL",   spread = 0.80, curl = 0.18, palmScale = -1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
}

M.GAUNTLETS_READY = {
  left  = { x = -76, y = 30, lift = -4, rot =  0.12, grip = 0.18, heat = 0.45, pose = "DORSAL",    spread = 0.68, curl = 0.22, palmScale =  1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
  right = { x =  84, y = 22, lift = 10, rot = -0.18, grip = 0.38, heat = 0.55, pose = "PALM_UP",   spread = 0.56, curl = 0.34, palmScale = -1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
}

M.GAUNTLETS_SLAM = {
  left  = { x = -78, y = 32, lift = -8, rot =  0.22, grip = 0.94, heat = 0.95, pose = "FIST",      spread = 0.14, curl = 0.92, palmScale =  1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
  right = { x =  78, y = 32, lift = -8, rot = -0.22, grip = 0.94, heat = 0.95, pose = "FIST",      spread = 0.14, curl = 0.92, palmScale = -1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
}

M.GAUNTLETS_GROUND_GRIP = {
  left  = { x = -64, y = 52, lift = 0, rot =  0.10, grip = 0.86, heat = 0.78, pose = "GROUND_GRIP", spread = 0.68, curl = 0.78, palmScale = 1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.05, zDepth = 1.0, trailIntensity = 0, grounded = true },
  right = { x =  64, y = 52, lift = 0, rot = -0.10, grip = 0.86, heat = 0.78, pose = "GROUND_GRIP", spread = 0.68, curl = 0.78, palmScale = 1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.05, zDepth = 1.0, trailIntensity = 0, grounded = true },
}

-- Shared zero-GC hand position & directional orientation helpers (used by Fases 2-5)
function M.getHandLocalPos(e, g, isLeft, bob)
  local faceSign = (e and e.facing == -1) and -1 or 1
  local baseX = (g and g.x) or (isLeft and -76 or 84)
  local baseY = (g and g.y) or (isLeft and 30 or 22)
  local lift = (g and g.lift) or 0
  local gx = baseX + ((g and g.worldOffX) or 0) * faceSign
  local gy = baseY + (bob or 0) - lift + ((g and g.worldOffY) or 0)
  return gx, gy
end

function M.getHandWorldPos(e, isLeft, bob)
  local gauntlets = e and e.gauntlets
  local g = nil
  if gauntlets then
    if isLeft then g = gauntlets.left else g = gauntlets.right end
  end
  local faceSign = (e and e.facing == -1) and -1 or 1
  local gx, gy = M.getHandLocalPos(e, g, isLeft, bob)
  return (e and e.x or 0) + gx * faceSign, (e and e.y or 0) + gy
end

local function computeFinalHandRot(pose, handRot, rotWorld, rotWorldMix, isLeft, faceSign)
  if rotWorld == nil or (rotWorldMix or 0) <= 0.001 then
    return handRot, 1.0
  end
  local mirroredAng = (faceSign == 1) and rotWorld or (PI - rotWorld)
  local targetLocalRot
  if pose == "FIST" or pose == "LIMP" or pose == "GROUND_GRIP" then
    targetLocalRot = mirroredAng - PI * 0.5
  elseif pose == "CLAP_FLAT" then
    targetLocalRot = mirroredAng + PI * 0.5
  else
    targetLocalRot = isLeft and (mirroredAng - PI) or mirroredAng
  end
  local mix = clamp01(rotWorldMix)
  local diff = ((targetLocalRot - handRot + PI) % TAU) - PI
  return handRot + diff * mix, (1.0 - mix)
end

-- ============================================================================
-- 1. Core Batched Geometric Helpers (Zero-GC, high FPS across 14-boss matrix)
-- ============================================================================

local function queueJoint(jx, jy, r)
  local idx = jCount + 1
  if idx > 16 then return end
  jCount = idx
  JX[idx], JY[idx], JR[idx] = jx, jy, r
end

local function flushJoints(pal)
  if jCount == 0 then return end
  vg.setFillColor(pal.jointDark)
  vg.beginPath()
  for i = 1, jCount do
    local x, y, r = JX[i], JY[i], JR[i]
    vg.moveTo(x + COS5[1] * r, y + SIN5[1] * r)
    vg.lineTo(x + COS5[2] * r, y + SIN5[2] * r)
    vg.lineTo(x + COS5[3] * r, y + SIN5[3] * r)
    vg.lineTo(x + COS5[4] * r, y + SIN5[4] * r)
    vg.lineTo(x + COS5[5] * r, y + SIN5[5] * r)
    vg.closePath()
  end
  vg.fill()
  jCount = 0
end

local function queuePhalanx(buf, count, x0, y0, x1, y1, w0, w1)
  local dx, dy = x1 - x0, y1 - y0
  local len = (dx * dx + dy * dy) ^ 0.5
  if len < 0.5 or count >= 10 then return count end
  local nx, ny = -dy / len, dx / len
  local b = count * 8
  buf[b + 1], buf[b + 2] = x0 - nx * w0, y0 - ny * w0
  buf[b + 3], buf[b + 4] = x1 - nx * w1, y1 - ny * w1
  buf[b + 5], buf[b + 6] = x1 + nx * w1, y1 + ny * w1
  buf[b + 7], buf[b + 8] = x0 + nx * w0, y0 + ny * w0
  return count + 1
end

local function queuePhalanxBox(buf, count, x0, y0, x1, y1, x2, y2, x3, y3)
  if count >= 10 then return count end
  local b = count * 8
  buf[b + 1], buf[b + 2] = x0, y0
  buf[b + 3], buf[b + 4] = x1, y1
  buf[b + 5], buf[b + 6] = x2, y2
  buf[b + 7], buf[b + 8] = x3, y3
  return count + 1
end

local function flushPhalanxBuf(buf, count, fillColor, inkColor)
  if count == 0 then return end
  vg.beginPath()
  for i = 0, count - 1 do
    local b = i * 8
    vg.moveTo(buf[b + 1], buf[b + 2])
    vg.lineTo(buf[b + 3], buf[b + 4])
    vg.lineTo(buf[b + 5], buf[b + 6])
    vg.lineTo(buf[b + 7], buf[b + 8])
    vg.closePath()
  end
  vg.setFillColor(fillColor)
  vg.fill()
  vg.setStrokeColor(inkColor)
  vg.setLineWidth(1.0)
  vg.stroke()
end

local function queueClaw(x0, y0, ang, len, w0, curveDir, slotIdx)
  local idx = cCount + 1
  if idx > 5 then return end
  cCount = idx
  CX[idx], CY[idx], CA[idx], CL[idx], CW[idx], CD[idx], CS[idx] = x0, y0, ang, len, w0, curveDir, slotIdx
end

-- Batched 5-vert plump teardrop lacquered orange claw tips (3 grouped passes, zero-GC)
local function flushClaws(_gr, pal, heat)
  if cCount == 0 then return end

  -- Build all claw pentagons into CLAW_Q and cache exact tips for fingertip sparks
  for i = 1, cCount do
    local x0, y0, ang, len, w0, curveDir = CX[i], CY[i], CA[i], CL[i], CW[i], CD[i]
    local ux, uy = cos(ang), sin(ang)
    local nx, ny = -uy, ux
    local cw = w0 * 1.08
    local v5x = x0 + ux * len + nx * (curveDir * len * 0.12)
    local v5y = y0 + uy * len + ny * (curveDir * len * 0.12)
    local b = (i - 1) * 10
    CLAW_Q[b + 1], CLAW_Q[b + 2]   = x0 + ux * (len * 0.44) - nx * (cw * 0.96), y0 + uy * (len * 0.44) - ny * (cw * 0.96)
    CLAW_Q[b + 3], CLAW_Q[b + 4]   = x0 - nx * cw, y0 - ny * cw
    CLAW_Q[b + 5], CLAW_Q[b + 6]   = x0 + nx * cw, y0 + ny * cw
    CLAW_Q[b + 7], CLAW_Q[b + 8]   = x0 + ux * (len * 0.62) + nx * (cw * 0.84), y0 + uy * (len * 0.62) + ny * (cw * 0.84)
    CLAW_Q[b + 9], CLAW_Q[b + 10]  = v5x, v5y
    local slotIdx = CS[i]
    if slotIdx then
      TIP_X[slotIdx] = v5x
      TIP_Y[slotIdx] = v5y
    end
  end

  -- Pass 1: filled lacquered claws + crisp ink border (reused path)
  vg.beginPath()
  for i = 0, cCount - 1 do
    local b = i * 10
    vg.moveTo(CLAW_Q[b + 1], CLAW_Q[b + 2])
    vg.lineTo(CLAW_Q[b + 3], CLAW_Q[b + 4])
    vg.lineTo(CLAW_Q[b + 5], CLAW_Q[b + 6])
    vg.lineTo(CLAW_Q[b + 7], CLAW_Q[b + 8])
    vg.lineTo(CLAW_Q[b + 9], CLAW_Q[b + 10])
    vg.closePath()
  end
  vg.setFillColor((heat and heat > 0.72) and pal.clawLit or pal.clawMid)
  vg.fill()
  vg.setStrokeColor(pal.porcelainInk)
  vg.setLineWidth(1.15)
  vg.stroke()

  -- Pass 2: upper lacquered specular ridges
  vg.beginPath()
  for i = 0, cCount - 1 do
    local b = i * 10
    local v1x, v1y = CLAW_Q[b + 1], CLAW_Q[b + 2]
    local tx, ty = CLAW_Q[b + 9], CLAW_Q[b + 10]
    local dx, dy = tx - v1x, ty - v1y
    vg.moveTo(v1x + dx * 0.25, v1y + dy * 0.25)
    vg.lineTo(v1x + dx * 0.80, v1y + dy * 0.80)
  end
  vg.setStrokeColor(pal.clawHi)
  vg.setLineWidth(0.9)
  vg.stroke()

  -- Pass 3: hot tip pentagons (only when heat > 0.72)
  if heat and heat > 0.72 then
    vg.setFillColor(pal.clawHi)
    vg.beginPath()
    for i = 0, cCount - 1 do
      local b = i * 10
      local tx, ty = CLAW_Q[b + 9], CLAW_Q[b + 10]
      vg.moveTo(tx + COS5[1] * 1.35, ty + SIN5[1] * 1.35)
      vg.lineTo(tx + COS5[2] * 1.35, ty + SIN5[2] * 1.35)
      vg.lineTo(tx + COS5[3] * 1.35, ty + SIN5[3] * 1.35)
      vg.lineTo(tx + COS5[4] * 1.35, ty + SIN5[4] * 1.35)
      vg.lineTo(tx + COS5[5] * 1.35, ty + SIN5[5] * 1.35)
      vg.closePath()
    end
    vg.fill()
  end

  cCount = 0
end

local function flushFingerBatch(gr, pal, heat, rimFlash)
  flushJoints(pal)
  local ink = (rimFlash > 0.05) and pal.goldHi or pal.porcelainInk
  flushPhalanxBuf(P1_Q, p1Count, pal.porcelainLit, ink)
  flushPhalanxBuf(P2_Q, p2Count, pal.porcelainMid, ink)
  p1Count, p2Count = 0, 0
  flushClaws(gr, pal, heat)
end

-- Queue complete multi-phalanx articulated finger into current hand batch
local function queueArticulatedFinger(bx, by, ang1, len1, w0, bend1, len2, bend2, clawLen, curveDir, hasP2, slotIdx)
  queueJoint(bx, by, max(1.3, w0 * 0.88))

  local x1 = bx + cos(ang1) * len1
  local y1 = by + sin(ang1) * len1
  local w1 = w0 * 0.90
  p1Count = queuePhalanx(P1_Q, p1Count, bx, by, x1, y1, w0, w1)

  local curX, curY, curAng, curW = x1, y1, ang1 + bend1, w1
  if hasP2 then
    queueJoint(curX, curY, max(1.15, curW * 0.88))
    local x2 = curX + cos(curAng) * len2
    local y2 = curY + sin(curAng) * len2
    local w2 = curW * 0.88
    p2Count = queuePhalanx(P2_Q, p2Count, curX, curY, x2, y2, curW, w2)
    curX, curY, curAng, curW = x2, y2, curAng + bend2, w2
  end

  queueJoint(curX, curY, max(1.05, curW * 0.82))
  queueClaw(curX, curY, curAng, clawLen, curW * 0.94, curveDir, slotIdx)
end

-- Detached chamfered ivory wrist cuff floating behind carpal base with dark mechanical opening
local function drawDetachedWristCuff(cx, cy, ang, halfW, length, lagX, lagY, gr, pal, heat, isVuln, rimFlash)
  vg.push()
  vg.translate(cx + lagX, cy + lagY)
  vg.rotate(ang)

  local hl = length * 0.5
  -- Main chamfered porcelain collar block (+X faces palm opening; nil rimIdx reuses path)
  POLY_SEG[1], POLY_SEG[2] = -hl, -halfW * 0.88
  POLY_SEG[3], POLY_SEG[4] =  hl - 1.2, -halfW
  POLY_SEG[5], POLY_SEG[6] =  hl - 1.2,  halfW
  POLY_SEG[7], POLY_SEG[8] = -hl,  halfW * 0.88
  drawPorcelainSegment(POLY_SEG, 8, gr, -hl, -halfW, hl, halfW, pal, 1.25, nil, nil, rimFlash)

  -- Lower-side 3D shade facet giving collar rectangular thickness
  POLY_QUAD[1], POLY_QUAD[2] = -hl + 0.6, halfW * 0.30
  POLY_QUAD[3], POLY_QUAD[4] =  hl - 1.8, halfW * 0.34
  POLY_QUAD[5], POLY_QUAD[6] =  hl - 1.8, halfW - 0.6
  POLY_QUAD[7], POLY_QUAD[8] = -hl + 0.6, halfW * 0.86 - 0.5
  vg.push(); vg.mulAlpha(0.32)
  vg.setFillColor(pal.porcelainShade)
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.pop()

  -- Recessed dark hollow mechanical mouth facing the detached palm (+X)
  POLY_QUAD[1], POLY_QUAD[2] = hl - 2.6, -halfW * 0.82
  POLY_QUAD[3], POLY_QUAD[4] = hl + 1.1, -halfW * 0.62
  POLY_QUAD[5], POLY_QUAD[6] = hl + 1.1,  halfW * 0.62
  POLY_QUAD[7], POLY_QUAD[8] = hl - 2.6,  halfW * 0.82
  vg.setFillColor(pal.jointDark)
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.setStrokeColor((rimFlash > 0.05) and pal.goldHi or pal.porcelainInk)
  vg.setLineWidth(1.1)
  vg.stroke()

  -- Subtle warm inner slit only during high energy / attack states
  if not isVuln and heat > 0.78 then
    vg.setStrokeColor(pal.clawLit)
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(hl - 0.9, -halfW * 0.42)
    vg.lineTo(hl - 0.9,  halfW * 0.42)
    vg.stroke()
  end

  vg.pop()
end

-- ============================================================================
-- 2. Pose Inference Fallback (matches updateHandPoseMetadata in abyssalMonolith.lua)
-- ============================================================================

local function resolveHandPose(g, e, isLeft, isVuln, grip)
  if g.pose ~= nil then
    return g.pose, clamp01(g.spread or 0.6), clamp01(g.curl or 0.25)
  end
  local st = e and e.actionState or "IDLE"
  local isImp = (e and (e.impactTimer or 0) > 0) or false
  local impSk = e and e.impactSkill

  if isVuln or st == "RECOVERY" or st == "PILLAR_STAGGER" then
    return "LIMP", 0.36, 0.46
  elseif isImp and impSk == "TECTONIC_SLAM" then
    local atkRight = ((e.impactHand or 1) >= 0)
    if (atkRight and not isLeft) or (not atkRight and isLeft) then
      return "FIST", 0.18, 0.88
    end
    return "DORSAL", 0.60, 0.30
  elseif isImp and (impSk == "EPICENTER_SURGE" or impSk == "CHARGE_STOP") then
    return "FIST", 0.14, 0.92
  elseif isImp and impSk == "SEISMIC_CLAP" then
    return "CLAP_FLAT", 0.40, 0.25
  elseif isImp and impSk == "PORCELAIN_SWEEP" then
    local atkRight = ((e.sweepHand or 1) >= 0)
    if (atkRight and not isLeft) or (not atkRight and isLeft) then
      return "CLAW_RAKE", 0.82, 0.42
    end
    return "DORSAL", 0.60, 0.30
  elseif isImp and (impSk == "FISSURE_SLAM" or impSk == "CROSS_SLASH" or impSk == "PILLAR_PULL") then
    return "CLAW_RAKE", 0.86, 0.44
  elseif isImp and impSk == "SALVO_FIRE" then
    return "POINT_CAST", 0.48, 0.16
  elseif isImp and (impSk == "PLATE_WHIRL" or impSk == "SIPHON_BURST") then
    return "CHANNEL", 0.92, 0.12
  elseif st == "SWEEPING_CLAW" then
    local atkRight = ((e.sweepHand or 1) >= 0)
    if (atkRight and not isLeft) or (not atkRight and isLeft) then
      return "CLAW_RAKE", 0.96, 0.34
    end
    return "DORSAL", 0.56, 0.34
  elseif st == "WINDUP_SWEEP" then
    local atkRight = ((e.sweepHand or 1) >= 0)
    if (atkRight and not isLeft) or (not atkRight and isLeft) then
      return "CLAW_RAKE", 0.88, 0.56
    end
    return "DORSAL", 0.54, 0.36
  elseif st == "WINDUP_SLAM" or st == "WINDUP_SLAM_FOLLOWUP" then
    local atkRight = ((-(e.impactHand or 1)) >= 0)
    if (atkRight and not isLeft) or (not atkRight and isLeft) then
      return "FIST", 0.12, 0.92
    end
    return "DORSAL", 0.52, 0.38
  elseif st == "WINDUP_EPICENTER" or st == "WINDUP_CHARGE" or st == "CHARGING" then
    return "FIST", 0.14, 0.92
  elseif st == "WINDUP_CLAP" then
    return "CLAP_FLAT", 0.72, 0.10
  elseif st == "WINDUP_SALVO" or st == "WINDUP_CATACLYSM" or st == "CHANNELING_CATACLYSM" then
    return "POINT_CAST", 0.60, 0.14
  elseif st == "WINDUP_FISSURE" or st == "WINDUP_CROSS_FISSURE" or st == "WINDUP_WHIRL" or st == "CHANNELING_SIPHON" then
    return "CLAW_RAKE", 0.78, 0.44
  elseif st == "WINDUP_PILLARS" or st == "WINDUP_BARRAGE" then
    return "PALM_UP", 0.74, 0.28
  elseif st == "PROPAGATING_SURGE" then
    return "CLAW_RAKE", 0.80, 0.46
  elseif st == "SKID_TURN" then
    if isLeft then return "CLAW_RAKE", 0.84, 0.56 else return "FIST", 0.16, 0.90 end
  elseif grip > 0.78 then
    return "FIST", 0.16, 0.88
  end

  if isLeft then
    return "DORSAL", 0.68, 0.22
  end
  return "PALM_UP", 0.56, 0.34
end

-- ============================================================================
-- 3. Six Articulated Porcelain Hand Poses (canonical: +X outward, -X medial)
-- ============================================================================

-- Pose 1: DORSAL (reference left hand — back of hand pointing outward-down, fanned fingers)
local function drawDorsalPose(spread, curl, lagX, lagY, gr, pal, heat, isVuln, rimFlash)
  local spF = spread - 0.68
  local cF = curl - 0.22

  -- Detached chamfered wrist cuff behind carpal base (tight reliquary gap)
  drawDetachedWristCuff(-14.8, -0.8, 0.05, 6.5, 7.2, lagX, lagY, gr, pal, heat, isVuln, rimFlash)

  -- Main faceted dorsal palm plate
  POLY_HAND[1], POLY_HAND[2]   = -10.5, -5.2
  POLY_HAND[3], POLY_HAND[4]   =   2.8, -7.8
  POLY_HAND[5], POLY_HAND[6]   =   8.6, -4.6
  POLY_HAND[7], POLY_HAND[8]   =   8.0,  5.6
  POLY_HAND[9], POLY_HAND[10]  =  -0.5,  8.8
  POLY_HAND[11], POLY_HAND[12] = -10.2,  4.8
  drawPorcelainSegment(POLY_HAND, 12, gr, -11, -8, 9, 9, pal, 1.3, 1, 3, rimFlash)

  -- Subtle lower-medial shade bevel facet
  POLY_TRI[1], POLY_TRI[2] = -10.2, 4.8
  POLY_TRI[3], POLY_TRI[4] =  -0.5, 8.8
  POLY_TRI[5], POLY_TRI[6] =   8.0, 5.6
  vg.push(); vg.mulAlpha(0.24)
  vg.setFillColor(pal.porcelainShade)
  tracePolyN(POLY_TRI, 6); vg.fill()
  vg.pop()

  -- Crisp dorsal metacarpal facet creases
  vg.setStrokeColor(pal.porcelainShade)
  vg.setLineWidth(0.95)
  vg.beginPath()
  vg.moveTo(-7.2, -1.0); vg.lineTo(7.0, -3.2)
  vg.moveTo(-5.6,  2.8); vg.lineTo(7.4,  2.4)
  vg.stroke()

  -- Sculpted thumb metacarpal saddle plate (medial +Y edge; nil rimIdx reuses path)
  POLY_SEG[1], POLY_SEG[2] = -8.6,  2.6
  POLY_SEG[3], POLY_SEG[4] = -1.6,  4.2
  POLY_SEG[5], POLY_SEG[6] = -1.0, 10.2
  POLY_SEG[7], POLY_SEG[8] = -7.8,  8.6
  drawPorcelainSegment(POLY_SEG, 8, gr, -9, 3, -1, 10, pal, 1.2, nil, nil, rimFlash)

  -- 4 fanned fingers (Pinky outer -Y -> Index inner +Y) + medial Thumb (batched!)
  queueArticulatedFinger(5.8, -5.8, -0.44 - spF * 0.24, 7.6, 2.08, 0.20 + cF * 0.35, 5.8, 0.22 + cF * 0.32, 6.4,  1, true,  5)
  queueArticulatedFinger(7.8, -2.5, -0.18 - spF * 0.11, 9.2, 2.28, 0.18 + cF * 0.38, 7.2, 0.20 + cF * 0.34, 7.2,  1, true,  4)
  queueArticulatedFinger(8.3,  1.2,  0.06 + spF * 0.04, 10.4, 2.42, 0.16 + cF * 0.40, 8.0, 0.20 + cF * 0.36, 7.6,  1, true,  3)
  queueArticulatedFinger(7.4,  4.8,  0.30 + spF * 0.18, 9.2, 2.32, 0.18 + cF * 0.40, 7.0, 0.20 + cF * 0.34, 7.2,  1, true,  2)
  queueArticulatedFinger(-3.2, 9.4,  0.96 + spF * 0.16, 7.6, 2.58, 0.12 + cF * 0.32, 0.0, 0.0,              7.0, -1, false, 1)
  flushFingerBatch(gr, pal, heat, rimFlash)
end

-- Pose 2: PALM_UP (reference right hand — cupped ventral palm, 5 fingers curling upward-outward)
local function drawPalmUpPose(spread, curl, lagX, lagY, gr, pal, heat, isVuln, rimFlash)
  local spF = spread - 0.56
  local cF = curl - 0.34

  -- Detached chamfered wrist cuff lower-medial (tight reliquary gap)
  drawDetachedWristCuff(-14.4, 1.6, -0.04, 6.4, 7.0, lagX, lagY, gr, pal, heat, isVuln, rimFlash)

  -- Back-to-front fingers sweeping outward (+X) then gracefully curling UPWARD (-Y)
  queueArticulatedFinger(8.0, 1.5, -0.36 + spF * 0.12, 7.4, 2.04, -0.58 - cF * 0.32, 5.8, -0.44 - cF * 0.25, 6.2, -1, true, 5)
  queueArticulatedFinger(7.8, 3.0, -0.22 + spF * 0.08, 8.8, 2.24, -0.62 - cF * 0.34, 6.8, -0.46 - cF * 0.28, 7.0, -1, true, 4)
  flushFingerBatch(gr, pal, heat, rimFlash)

  -- Cupped angular ventral palm plate
  POLY_HAND[1], POLY_HAND[2]   = -10.0, -2.0
  POLY_HAND[3], POLY_HAND[4]   =  -3.4, -6.8
  POLY_HAND[5], POLY_HAND[6]   =   7.8, -3.6
  POLY_HAND[7], POLY_HAND[8]   =  10.4,  2.8
  POLY_HAND[9], POLY_HAND[10]  =   2.2,  7.8
  POLY_HAND[11], POLY_HAND[12] =  -9.6,  5.8
  drawPorcelainSegment(POLY_HAND, 12, gr, -10, -6, 10, 7.5, pal, 1.3, 1, 3, rimFlash)

  -- Recessed palmar hollow facet for 3D cupped depth
  POLY_QUAD[1], POLY_QUAD[2] = -5.6, -1.6
  POLY_QUAD[3], POLY_QUAD[4] =  4.2, -1.8
  POLY_QUAD[5], POLY_QUAD[6] =  6.2,  3.2
  POLY_QUAD[7], POLY_QUAD[8] = -4.2,  4.2
  vg.push(); vg.mulAlpha(0.28)
  vg.setFillColor(pal.porcelainShade)
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.pop()
  vg.setStrokeColor(pal.porcelainShade)
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(-4.8, 1.8); vg.lineTo(5.2, 0.2)
  vg.moveTo(-0.5, 4.4); vg.lineTo(2.0, -1.8)
  vg.stroke()

  -- Foreground fingers curling UP cleanly along the cupped knuckle rim (batched!)
  queueArticulatedFinger(6.6,  1.4, -0.44 - spF * 0.06, 9.6, 2.38, -0.66 - cF * 0.34, 7.2, -0.44 - cF * 0.28, 7.2, -1, true,  3)
  queueArticulatedFinger(3.4,  0.2, -0.78 - spF * 0.14, 8.6, 2.30, -0.58 - cF * 0.34, 6.6, -0.36 - cF * 0.24, 6.8, -1, true,  2)
  queueArticulatedFinger(-3.6, -3.6, -1.24 - spF * 0.14, 7.4, 2.48,  0.42 + cF * 0.22, 0.0,  0.0,              6.6,  1, false, 1)
  flushFingerBatch(gr, pal, heat, rimFlash)
end

-- Pose 3: FIST (wrist above -Y, broad striking knuckles + 4 folded porcelain blocks + locking thumb)
local function drawFistPose(_spread, curl, lagX, lagY, gr, pal, heat, isVuln, rimFlash)
  local tuck = (curl - 0.85) * 2.4

  -- Detached wrist cuff hovering above (-Y)
  drawDetachedWristCuff(0, -15.5, 1.5708, 7.2, 7.2, lagX, lagY, gr, pal, heat, isVuln, rimFlash)

  -- Broad angular dorsal metacarpal shell (compact volume matching open hand)
  POLY_HAND[1], POLY_HAND[2]   = -10.4, -8.5
  POLY_HAND[3], POLY_HAND[4]   =  10.4, -8.5
  POLY_HAND[5], POLY_HAND[6]   =  12.4, -1.0
  POLY_HAND[7], POLY_HAND[8]   =  10.8,  6.2
  POLY_HAND[9], POLY_HAND[10]  = -10.8,  6.2
  POLY_HAND[11], POLY_HAND[12] = -12.4, -1.2
  drawPorcelainSegment(POLY_HAND, 12, gr, -13, -9, 13, 6, pal, 1.35, 1, 3, rimFlash)

  -- Upper knuckle ridge bevel highlight
  vg.setStrokeColor(pal.porcelainShade)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(-9.6, -1.6); vg.lineTo(10.0, -1.6)
  vg.stroke()

  -- Queue 4 tightly curled porcelain finger blocks + dark joints + compact orange tips
  local colY = 5.4 - tuck * 0.45
  local clawH = 6.2 - max(0, tuck) * 0.5
  for i = 0, 3 do
    local cx = -7.2 + i * 4.8
    local cw = (i == 1 or i == 2) and 2.35 or 2.15
    local hSeg = (i == 1 or i == 2) and 6.2 or 5.6
    queueJoint(cx, colY - 0.2, 1.75)
    if i % 2 == 0 then
      p1Count = queuePhalanxBox(P1_Q, p1Count, cx - cw, colY - 0.6, cx + cw, colY - 0.6, cx + cw * 0.92, colY + hSeg, cx - cw * 0.92, colY + hSeg)
    else
      p2Count = queuePhalanxBox(P2_Q, p2Count, cx - cw, colY - 0.6, cx + cw, colY - 0.6, cx + cw * 0.92, colY + hSeg, cx - cw * 0.92, colY + hSeg)
    end
    queueJoint(cx, colY + hSeg, 1.3)
    queueClaw(cx, colY + hSeg + 0.6, 1.5708, clawH, cw * 0.88, (i < 2) and 1 or -1, i + 2)
  end

  -- Queue locking thumb folding diagonally across medial front (-X -> +X)
  queueJoint(-9.6, 1.4, 1.9)
  p1Count = queuePhalanx(P1_Q, p1Count, -9.6, 1.4, -1.6, 4.6, 2.55, 2.30)
  queueJoint(-1.6, 4.6, 1.55)
  queueClaw(-1.6, 4.6, 0.30, 6.2, 2.25, 1, 1)
  flushFingerBatch(gr, pal, heat, rimFlash)
end

-- Pose 4: CLAP_FLAT (wrist below +Y, tall foreshortened 3/4 bladed palm reaching straight UP -Y)
local function drawClapFlatPose(spread, curl, lagX, lagY, gr, pal, heat, isVuln, rimFlash)
  local spF = spread - 0.50
  local cF = curl * 0.5

  -- Detached wrist cuff below (+Y)
  drawDetachedWristCuff(0, 17.5, -1.5708, 6.2, 7.2, lagX, lagY, gr, pal, heat, isVuln, rimFlash)

  -- Tall bladed 3/4 palm plate reaching upward (-Y), clapping face toward medial (-X)
  POLY_HAND[1], POLY_HAND[2]   = -6.8,  10.8
  POLY_HAND[3], POLY_HAND[4]   =  6.2,  10.8
  POLY_HAND[5], POLY_HAND[6]   =  8.2,   1.8
  POLY_HAND[7], POLY_HAND[8]   =  6.4,  -8.2
  POLY_HAND[9], POLY_HAND[10]  = -5.8,  -8.6
  POLY_HAND[11], POLY_HAND[12] = -7.6,   1.4
  drawPorcelainSegment(POLY_HAND, 12, gr, -8, -9, 8, 11, pal, 1.3, 11, 9, rimFlash)

  -- Medial clapping edge bevel
  POLY_QUAD[1], POLY_QUAD[2] = -6.8, 10.2
  POLY_QUAD[3], POLY_QUAD[4] = -3.4, 10.2
  POLY_QUAD[5], POLY_QUAD[6] = -2.4, -7.8
  POLY_QUAD[7], POLY_QUAD[8] = -5.6, -8.2
  vg.push(); vg.mulAlpha(0.24)
  vg.setFillColor(pal.porcelainShade)
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.pop()

  -- 4 tall bladed fingers reaching straight up (-Y) with slight inward medial cup (batched!)
  local splay = spF * 0.24
  queueArticulatedFinger(-4.2, -8.4, -1.68 - splay * 0.9, 9.6, 2.40, -0.06 - cF * 0.28, 7.4, -0.08 - cF * 0.22, 6.8, -1, true,  2)
  queueArticulatedFinger(-0.6, -8.8, -1.58 - splay * 0.2, 10.8, 2.50, -0.04 - cF * 0.26, 8.2, -0.06 - cF * 0.20, 7.2, -1, true,  3)
  queueArticulatedFinger( 3.0, -8.4, -1.48 + splay * 0.5, 9.8, 2.38, -0.05 - cF * 0.26, 7.4, -0.08 - cF * 0.22, 6.8, -1, true,  4)
  queueArticulatedFinger( 6.0, -7.2, -1.36 + splay * 1.1, 8.0, 2.20, -0.08 - cF * 0.24, 6.2, -0.10 - cF * 0.22, 6.0, -1, true,  5)
  queueArticulatedFinger(-7.2,  3.2, -2.10 - splay * 0.5, 7.8, 2.52,  0.14 - cF * 0.14, 0.0,  0.0,              6.6,  1, false, 1)
  flushFingerBatch(gr, pal, heat, rimFlash)
end

-- Pose 5: CHANNEL (open splayed arcane hand radiating ~105° arc across 5 fingers)
local function drawChannelPose(spread, curl, lagX, lagY, gr, pal, heat, isVuln, rimFlash)
  local spF = spread - 0.85
  local cF = curl

  -- Detached wrist cuff
  drawDetachedWristCuff(-16.2, 0, 0.0, 6.2, 7.4, lagX, lagY, gr, pal, heat, isVuln, rimFlash)

  -- Open hexagonal arcane palm plate
  POLY_HAND[1], POLY_HAND[2]   = -10.0, -4.6
  POLY_HAND[3], POLY_HAND[4]   =  -0.5, -8.6
  POLY_HAND[5], POLY_HAND[6]   =   8.6, -5.2
  POLY_HAND[7], POLY_HAND[8]   =   9.4,  4.8
  POLY_HAND[9], POLY_HAND[10]  =  -0.2,  8.6
  POLY_HAND[11], POLY_HAND[12] = -10.0,  4.8
  drawPorcelainSegment(POLY_HAND, 12, gr, -10, -9, 10, 9, pal, 1.3, 1, 3, rimFlash)

  -- Central recessed diamond glyph inside palm
  vg.setFillColor(pal.jointDark)
  vg.beginPath()
  vg.moveTo(-0.4, -3.8); vg.lineTo(3.2, 0.0); vg.lineTo(-0.4, 3.8); vg.lineTo(-4.0, 0.0)
  vg.closePath(); vg.fill()
  if not isVuln and heat > 0.78 then
    vg.setStrokeColor(pal.clawLit)
    vg.setLineWidth(1.0)
    vg.stroke()
    vg.setFillColor(pal.clawHi)
    vg.fillCircle(-0.4, 0.0, 1.35, 6)
  else
    vg.setStrokeColor(pal.porcelainShade)
    vg.setLineWidth(0.9)
    vg.stroke()
  end

  -- 5 wide-splayed fingers radiating across ~105° arc (batched!)
  queueArticulatedFinger(-2.0, -8.0, -1.20 - spF * 0.25, 8.2, 2.45, -0.06 + cF * 0.25, 0.0, 0.0, 6.8, -1, false, 1)
  queueArticulatedFinger( 5.8, -5.8, -0.58 - spF * 0.16, 9.8, 2.25, -0.04 + cF * 0.30, 7.6, 0.06 + cF * 0.25, 7.2, -1, true,  2)
  queueArticulatedFinger( 8.6, -1.0, -0.08 + spF * 0.02, 11.0, 2.38, 0.02 + cF * 0.30, 8.4, 0.06 + cF * 0.25, 7.6,  1, true,  3)
  queueArticulatedFinger( 7.6,  3.8,  0.34 + spF * 0.16, 9.8, 2.20,  0.06 + cF * 0.30, 7.4, 0.08 + cF * 0.25, 7.0,  1, true,  4)
  queueArticulatedFinger( 3.6,  7.0,  0.74 + spF * 0.24, 8.0, 2.00,  0.10 + cF * 0.28, 6.0, 0.10 + cF * 0.24, 6.2,  1, true,  5)
  flushFingerBatch(gr, pal, heat, rimFlash)
end

-- Pose 6: LIMP (disconnected wide gap wrist, narrowed palm hanging downward, slack drooping fingers)
local function drawLimpPose(spread, curl, lagX, lagY, gr, pal, heat, isVuln, rimFlash)
  local drp = (curl - 0.46) * 0.25
  local spF = spread - 0.36

  -- Wider telekinetic separation above wrist (-Y)
  drawDetachedWristCuff(0, -16.8, 1.5708, 5.8, 7.0, lagX, lagY, gr, pal, heat, isVuln, rimFlash)

  -- Narrowed hanging palm plate
  POLY_HAND[1], POLY_HAND[2]   = -7.2, -8.4
  POLY_HAND[3], POLY_HAND[4]   =  7.2, -8.4
  POLY_HAND[5], POLY_HAND[6]   =  8.2,  2.2
  POLY_HAND[7], POLY_HAND[8]   =  5.4,  8.6
  POLY_HAND[9], POLY_HAND[10]  = -5.4,  8.6
  POLY_HAND[11], POLY_HAND[12] = -8.2,  2.2
  drawPorcelainSegment(POLY_HAND, 12, gr, -8, -8.5, 8, 8.6, pal, 1.25, 1, 3, rimFlash)

  -- Subtle vertical fold lines showing relaxed hand tension
  vg.setStrokeColor(pal.porcelainShade)
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(-2.6, -5.0); vg.lineTo(-2.2, 6.2)
  vg.moveTo( 2.6, -5.0); vg.lineTo( 2.2, 6.2)
  vg.stroke()

  -- 5 slack fingers drooping steeply downward (+Y) and gently curled inward (-X) (batched!)
  queueArticulatedFinger(-7.4, -0.5, 1.98 - spF * 0.14, 7.0, 2.35, -0.22 - drp, 0.0, 0.0, 6.0, -1, false, 1)
  queueArticulatedFinger(-4.4,  8.0, 1.72 - spF * 0.08, 8.4, 2.15, -0.20 - drp, 6.4, -0.18 - drp, 6.0, -1, true, 2)
  queueArticulatedFinger(-0.8,  8.6, 1.62,              9.4, 2.25, -0.18 - drp, 7.2, -0.18 - drp, 6.4, -1, true, 3)
  queueArticulatedFinger( 2.8,  8.2, 1.54 + spF * 0.08, 8.6, 2.12, -0.20 - drp, 6.4, -0.20 - drp, 6.0, -1, true, 4)
  queueArticulatedFinger( 5.8,  6.8, 1.44 + spF * 0.14, 7.0, 1.92, -0.22 - drp, 5.2, -0.22 - drp, 5.4, -1, true, 5)
  flushFingerBatch(gr, pal, heat, rimFlash)
end

-- Pose 7: CLAW_RAKE (wide tense forward-leaning palm, 4 curled talons in ~72° arc, sharper claws)
local function drawClawRakePose(spread, curl, lagX, lagY, gr, pal, heat, isVuln, rimFlash)
  local spF = spread - 0.72
  local cF = curl - 0.45

  -- Detached chamfered wrist cuff slightly angled behind carpal base
  drawDetachedWristCuff(-15.6, -1.0, 0.04, 6.4, 7.2, lagX, lagY, gr, pal, heat, isVuln, rimFlash)

  -- Wide tense angular palm leaning forward along +X
  POLY_HAND[1], POLY_HAND[2]   = -11.0, -5.8
  POLY_HAND[3], POLY_HAND[4]   =   2.4, -9.2
  POLY_HAND[5], POLY_HAND[6]   =  10.2, -5.2
  POLY_HAND[7], POLY_HAND[8]   =  10.6,  4.8
  POLY_HAND[9], POLY_HAND[10]  =   1.8,  9.0
  POLY_HAND[11], POLY_HAND[12] = -10.8,  5.6
  drawPorcelainSegment(POLY_HAND, 12, gr, -11, -9, 11, 9, pal, 1.35, 1, 3, rimFlash)

  -- Lower shade bevel facet for curved claw tension
  POLY_TRI[1], POLY_TRI[2] = -10.8, 5.6
  POLY_TRI[3], POLY_TRI[4] =   1.8, 9.0
  POLY_TRI[5], POLY_TRI[6] =  10.6, 4.8
  vg.push(); vg.mulAlpha(0.26)
  vg.setFillColor(pal.porcelainShade)
  tracePolyN(POLY_TRI, 6); vg.fill()
  vg.pop()

  -- Two crisp dorsal tension creases converging toward knuckles
  vg.setStrokeColor(pal.porcelainShade)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(-7.8, -1.8); vg.lineTo(8.8, -3.6)
  vg.moveTo(-6.6,  2.4); vg.lineTo(9.0,  2.0)
  vg.stroke()

  -- Sculpted lateral thumb ridge
  POLY_SEG[1], POLY_SEG[2] = -8.4,  2.8
  POLY_SEG[3], POLY_SEG[4] = -1.2,  4.4
  POLY_SEG[5], POLY_SEG[6] = -0.4, 10.6
  POLY_SEG[7], POLY_SEG[8] = -7.6,  9.0
  drawPorcelainSegment(POLY_SEG, 8, gr, -9, 3, 0, 11, pal, 1.2, nil, nil, rimFlash)

  -- 4 fierce arched fingers (~72° fan) + sharper lacquered claws (~20% longer) + tense thumb
  queueArticulatedFinger(7.2, -6.2, -0.64 - spF * 0.24, 8.2, 2.12, 0.36 + cF * 0.34, 6.2, 0.42 + cF * 0.30, 7.6,  1, true,  5)
  queueArticulatedFinger(9.6, -2.6, -0.24 - spF * 0.12, 9.8, 2.34, 0.34 + cF * 0.36, 7.6, 0.40 + cF * 0.32, 8.6,  1, true,  4)
  queueArticulatedFinger(10.4, 1.2,  0.14 + spF * 0.06, 10.8, 2.48, 0.32 + cF * 0.38, 8.4, 0.40 + cF * 0.34, 9.0,  1, true,  3)
  queueArticulatedFinger(8.8,  5.0,  0.54 + spF * 0.22, 9.4, 2.32, 0.38 + cF * 0.36, 7.2, 0.44 + cF * 0.32, 8.4,  1, true,  2)
  queueArticulatedFinger(-2.6, 9.8,  1.06 + spF * 0.18, 8.0, 2.60, 0.28 + cF * 0.28, 0.0, 0.0,              8.0, -1, false, 1)
  flushFingerBatch(gr, pal, heat, rimFlash)
end

-- Pose 8: POINT_CAST (arrow/conduit palm aligned straight along +X with active central diamond glyph)
local function drawPointCastPose(spread, curl, lagX, lagY, gr, pal, heat, isVuln, rimFlash)
  local spF = spread - 0.52
  local cF = curl - 0.20

  -- Detached chamfered wrist cuff directly aligned behind conduit axis
  drawDetachedWristCuff(-16.6, 0, 0.0, 6.0, 7.4, lagX, lagY, gr, pal, heat, isVuln, rimFlash)

  -- Elongated arrow/conduit faceted palm plate aiming along +X
  POLY_HAND[1], POLY_HAND[2]   = -10.6, -4.6
  POLY_HAND[3], POLY_HAND[4]   =  -1.2, -7.8
  POLY_HAND[5], POLY_HAND[6]   =   9.6, -4.8
  POLY_HAND[7], POLY_HAND[8]   =  11.8,  0.0
  POLY_HAND[9], POLY_HAND[10]  =   9.6,  4.8
  POLY_HAND[11], POLY_HAND[12] =  -1.2,  7.8
  drawPorcelainSegment(POLY_HAND, 12, gr, -11, -8, 12, 8, pal, 1.3, 1, 3, rimFlash)

  -- Central recessed diamond firing glyph (active when not vuln & heat > 0.42, crisp — zero blurry halo)
  vg.setFillColor(pal.jointDark)
  vg.beginPath()
  vg.moveTo(0.2, -4.0); vg.lineTo(4.6, 0.0); vg.lineTo(0.2, 4.0); vg.lineTo(-4.2, 0.0)
  vg.closePath(); vg.fill()
  if not isVuln and heat > 0.42 then
    vg.setStrokeColor(pal.clawLit)
    vg.setLineWidth(1.1)
    vg.stroke()
    vg.setFillColor(heat > 0.78 and pal.circuitCore or pal.clawHi)
    vg.beginPath()
    vg.moveTo(0.2, -2.2); vg.lineTo(2.6, 0.0); vg.lineTo(0.2, 2.2); vg.lineTo(-2.2, 0.0)
    vg.closePath(); vg.fill()
  else
    vg.setStrokeColor(pal.porcelainShade)
    vg.setLineWidth(0.9)
    vg.stroke()
  end

  -- Index & middle aligned nearly parallel along +X; ring & pinky splayed back as stabilizers; thumb tucked
  queueArticulatedFinger(9.6, -3.2, -0.08 - spF * 0.08, 10.6, 2.32, 0.04 + cF * 0.14, 8.2, 0.04 + cF * 0.12, 7.6, -1, true,  2)
  queueArticulatedFinger(10.6, 0.6,  0.04 + spF * 0.04, 11.4, 2.40, -0.02 + cF * 0.12, 8.8, -0.02 + cF * 0.10, 8.0,  1, true,  3)
  queueArticulatedFinger(7.8,  4.6,  0.48 + spF * 0.22, 8.4,  2.14, 0.14 + cF * 0.24, 6.4, 0.16 + cF * 0.20, 6.4,  1, true,  4)
  queueArticulatedFinger(3.2,  6.8,  0.84 + spF * 0.26, 6.8,  1.96, 0.18 + cF * 0.24, 5.2, 0.18 + cF * 0.22, 5.6,  1, true,  5)
  queueArticulatedFinger(-2.2, -7.2, -0.82 - spF * 0.12, 6.6, 2.38, 0.24 + cF * 0.16, 0.0, 0.0,              6.0,  1, false, 1)
  flushFingerBatch(gr, pal, heat, rimFlash)
end

-- Pose 9: GROUND_GRIP (3/4 top-down hand planted on rock, 5 arched fingers gripping edge + micro-cracks)
local function drawGroundGripPose(spread, curl, lagX, lagY, gr, pal, heat, isVuln, rimFlash)
  local spF = spread - 0.68
  local cF = curl - 0.65
  local pressY = (curl - 0.5) * 2.2

  -- Micro-fissures radiating from claw anchor points under load (crisp stone cracks, zero blurry halo)
  if not isVuln and (heat > 0.28 or curl > 0.45) then
    local stress = clamp01(max((curl - 0.35) * 1.4, (heat - 0.25) * 1.1))
    local fPal = mats.FISSURE_PAL
    vg.beginPath()
    -- Thumb crack (-10, 12)
    vg.moveTo(-10.0, 12.0 + pressY * 0.4); vg.lineTo(-14.6, 14.2 + pressY * 0.4); vg.lineTo(-18.2, 12.8 + pressY * 0.4)
    -- Index crack (-6, 17)
    vg.moveTo(-6.0, 17.0 + pressY * 0.4);  vg.lineTo(-8.8, 21.8 + pressY * 0.4);  vg.lineTo(-12.2, 23.6 + pressY * 0.4)
    -- Middle/Ring crack (-1, 18.5) -> (5, 17.5)
    vg.moveTo(-1.0, 18.5 + pressY * 0.4);  vg.lineTo(0.8, 23.8 + pressY * 0.4);   vg.lineTo(3.8, 25.4 + pressY * 0.4)
    vg.moveTo(5.0, 17.5 + pressY * 0.4);   vg.lineTo(8.2, 21.6 + pressY * 0.4)
    -- Pinky crack (11, 14)
    vg.moveTo(11.0, 14.0 + pressY * 0.4);  vg.lineTo(15.6, 16.4 + pressY * 0.4);  vg.lineTo(18.4, 15.0 + pressY * 0.4)
    vg.setStrokeColor(fPal.crackOuter)
    vg.setLineWidth(2.0)
    vg.stroke()

    vg.push()
    vg.mulAlpha(0.45 + 0.45 * stress)
    vg.setStrokeColor(pal.circuitGlow)
    vg.setLineWidth(0.95)
    vg.stroke()
    vg.pop()
  end

  -- Detached chamfered wrist cuff poised behind the planted palm (-Y)
  drawDetachedWristCuff(-1.2, -14.8 + pressY * 0.65, 1.5708, 6.6, 7.0, lagX, lagY, gr, pal, heat, isVuln, rimFlash)

  -- Foreshortened 3/4 dorsal palm plate bearing weight downward onto the stone edge
  POLY_HAND[1], POLY_HAND[2]   = -11.4, -7.2 + pressY
  POLY_HAND[3], POLY_HAND[4]   =  10.6, -7.6 + pressY
  POLY_HAND[5], POLY_HAND[6]   =  13.2, -0.4 + pressY
  POLY_HAND[7], POLY_HAND[8]   =  11.8,  5.2 + pressY
  POLY_HAND[9], POLY_HAND[10]  = -11.8,  5.0 + pressY
  POLY_HAND[11], POLY_HAND[12] = -13.0, -0.8 + pressY
  drawPorcelainSegment(POLY_HAND, 12, gr, -13, -8 + pressY, 13, 6 + pressY, pal, 1.35, 1, 3, rimFlash)

  -- Front knuckle bevel shade facet
  POLY_QUAD[1], POLY_QUAD[2] = -11.6, 1.0 + pressY
  POLY_QUAD[3], POLY_QUAD[4] =  12.2, 1.0 + pressY
  POLY_QUAD[5], POLY_QUAD[6] =  11.5, 4.9 + pressY
  POLY_QUAD[7], POLY_QUAD[8] = -11.5, 4.7 + pressY
  vg.push(); vg.mulAlpha(0.30)
  vg.setFillColor(pal.porcelainShade)
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.pop()

  -- 3 metacarpal tension creases converging from carpus toward knuckles
  vg.setStrokeColor(pal.porcelainShade)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(-4.8, -6.2 + pressY); vg.lineTo(-6.6, 3.8 + pressY)
  vg.moveTo(-0.4, -6.4 + pressY); vg.lineTo(-1.0, 4.2 + pressY)
  vg.moveTo( 4.2, -6.2 + pressY); vg.lineTo( 4.8, 3.9 + pressY)
  vg.stroke()

  -- 5 arched fingers driving glowing claws straight into the basalt lip (batched zero-GC)
  queueArticulatedFinger(-10.8, 2.0 + pressY, 2.12 - spF * 0.14, 7.0, 2.62, -0.20 - cF * 0.16, 0.0, 0.0,              6.8, -1, false, 1)
  queueArticulatedFinger( -6.8, 4.6 + pressY, 1.74 - spF * 0.14, 6.8, 2.40, -0.10 - cF * 0.18, 4.8, -0.06 - cF * 0.12, 7.4, -1, true,  2)
  queueArticulatedFinger( -1.4, 5.0 + pressY, 1.58,              7.4, 2.50, -0.04 - cF * 0.14, 5.2, -0.04 - cF * 0.10, 8.0,  1, true,  3)
  queueArticulatedFinger(  4.0, 4.7 + pressY, 1.44 + spF * 0.12, 6.8, 2.34,  0.08 + cF * 0.14, 4.8,  0.06 + cF * 0.10, 7.4,  1, true,  4)
  queueArticulatedFinger(  9.0, 3.8 + pressY, 1.26 + spF * 0.20, 5.6, 2.10,  0.14 + cF * 0.16, 4.0,  0.10 + cF * 0.12, 6.4,  1, true,  5)
  flushFingerBatch(gr, pal, heat, rimFlash)
end

-- ============================================================================
-- 4. Ground Contact Shadows, Motion Trails & Master Porcelain Hands Renderer
-- ============================================================================

function M.drawHandGroundShadows(e, bob, isVuln, _isEnraged, _isP3, overrideGauntlets)
  local gauntlets = overrideGauntlets or (e and e.gauntlets) or M.DEFAULT_GAUNTLETS
  local groundBaseY = 66 + (isVuln and 8 or 0)
  for sIdx = 1, 2 do
    local isLeft = (sIdx == 1)
    local g
    if isLeft then g = gauntlets.left else g = gauntlets.right end
    if g then
      local hAlpha = (g.alpha ~= nil) and clamp01(g.alpha) or 1.0
      if not g.hidden and hAlpha > 0.01 then
        local gx, gy = M.getHandLocalPos(e, g, isLeft, bob)
        local handScale = (g.scale ~= nil) and g.scale or 1.0
        local shadowY, rx, ry, alpha
        if g.grounded or g.pose == "GROUND_GRIP" then
          shadowY = gy + 13 * handScale
          rx = max(8, 20 * handScale)
          ry = rx * 0.40
          alpha = 0.62 * hAlpha
        else
          shadowY = groundBaseY + (g.worldOffY or 0)
          local hAbove = max(0, shadowY - gy)
          local hNorm = clamp01(hAbove / 120)
          rx = max(6, (23 * handScale) * (1.0 - 0.36 * hNorm))
          ry = rx * 0.36
          alpha = 0.56 * (1.0 - 0.55 * hNorm) * hAlpha
        end
        vg.setFillColor(0.03, 0.02, 0.02, alpha * 0.65)
        vg.fillEllipse(gx, shadowY, rx * 1.25, ry * 1.22, 0, 16)
        vg.setFillColor(0, 0, 0, alpha)
        vg.fillEllipse(gx, shadowY, rx * 0.72, ry * 0.72, 0, 14)
      end
    end
  end
end

local function drawHandTrail(g, pal, isVuln)
  if isVuln then return end
  local ti = g.trailIntensity or 0
  if ti <= 0.04 then return end
  local trail = g.trail
  local count = g.trailCount or 0
  if not trail or count < 2 then return end
  local head = g.trailHead or 0
  if head < 1 or head > 5 then return end

  -- 3 thin smear ribbons (center + ±9px flanks perpendicular to travel direction)
  local prevX, prevY = nil, nil
  for i = 0, count - 1 do
    local idx = ((head - count + i) % 5) + 1
    local pt = trail[idx]
    if pt and pt.valid then
      if prevX ~= nil then
        local dx, dy = pt.x - prevX, pt.y - prevY
        local len = sqrt(dx * dx + dy * dy)
        if len >= 0.8 then
          local nx, ny = -dy / len, dx / len
          local frac = i / max(1, count - 1)
          local aLine = (0.08 + 0.34 * frac) * ti
          vg.push()
          vg.mulAlpha(aLine)
          vg.setStrokeColor(frac > 0.55 and pal.circuitHot or pal.clawLit)
          vg.setLineWidth(1.4 + frac * 1.2)
          vg.beginPath()
          vg.moveTo(prevX, prevY); vg.lineTo(pt.x, pt.y)
          vg.moveTo(prevX + nx * 9, prevY + ny * 9); vg.lineTo(pt.x + nx * 9, pt.y + ny * 9)
          vg.moveTo(prevX - nx * 9, prevY - ny * 9); vg.lineTo(pt.x - nx * 9, pt.y - ny * 9)
          vg.stroke()
          vg.pop()
        end
      end
      prevX, prevY = pt.x, pt.y
    end
  end

  -- 2-3 compact translucent diamond afterimages at recent trail samples
  local startIdx = max(0, count - 3)
  for i = startIdx, count - 2 do
    local idx = ((head - count + i) % 5) + 1
    local pt = trail[idx]
    if pt and pt.valid then
      local frac = (i - startIdx + 1) / max(1, count - startIdx)
      local s = (pt.scale or 1.0) * (0.72 + 0.22 * frac)
      local aSil = (0.12 + 0.12 * frac) * ti
      vg.push()
      vg.translate(pt.x, pt.y)
      vg.rotate(pt.rot or 0)
      vg.scale(s, s)
      vg.mulAlpha(aSil)
      vg.setFillColor(frac > 0.5 and pal.porcelainLit or pal.clawMid)
      vg.beginPath()
      vg.moveTo(-11, 0); vg.lineTo(0, -8); vg.lineTo(13, 0); vg.lineTo(0, 8)
      vg.closePath(); vg.fill()
      vg.pop()
    end
  end
end

function M.drawFloatingPorcelainHands(e, bob, fc, isVuln, isEnraged, isP3, isWindup, rimFlash, overrideGauntlets, passMode, allowEffects)
  if allowEffects == nil then allowEffects = true end
  local gauntlets = overrideGauntlets or (e and e.gauntlets) or M.DEFAULT_GAUNTLETS
  if passMode == "behind" then
    local gl0, gr0 = gauntlets.left, gauntlets.right
    local lb = gl0 and (not gl0.hidden) and (gl0.zDepth ~= nil) and (gl0.zDepth < 0)
    local rb = gr0 and (not gr0.hidden) and (gr0.zDepth ~= nil) and (gr0.zDepth < 0)
    if not lb and not rb then return end
  end
  local pal, gr = selectPalette(isVuln, isEnraged, isP3)
  local rf = rimFlash or 0
  local isImpacting = (overrideGauntlets == nil) and (e ~= nil) and ((e.impactTimer or 0) > 0)
  local impSkill = e and e.impactSkill
  local impProg = isImpacting and clamp01((e.impactTimer or 0) / max(1, (e and e.impactMaxTimer) or 18)) or 0
  local fCount = fc or 0
  local faceSign = (e and e.facing == -1) and -1 or 1

  local gl = gauntlets.left
  local grh = gauntlets.right
  local lcx, lcy = M.getHandLocalPos(e, gl, true, bob)
  local rcx, rcy = M.getHandLocalPos(e, grh, false, bob)

  for sIdx = 1, 2 do
    local isLeft = (sIdx == 1)
    local g
    if isLeft then g = gl else g = grh end
    if g then
      local hAlpha = (g.alpha ~= nil) and clamp01(g.alpha) or 1.0
      local zD = (g.zDepth ~= nil) and g.zDepth or 1.0
      local isBehind = (zD < 0)
      local shouldDraw = (not g.hidden) and (hAlpha > 0.01)
        and ((passMode == nil)
          or (passMode == "behind" and isBehind)
          or (passMode == "front" and not isBehind))
      if shouldDraw then
        local fadeHand = (hAlpha < 0.999)
        if fadeHand then
          vg.push()
          vg.mulAlpha(hAlpha)
        end
        local sign = isLeft and -1 or 1
        local gx = isLeft and lcx or rcx
        local gy = isLeft and lcy or rcy
        local handRot = g.rot or 0
        local handScale = (g.scale ~= nil) and g.scale or 1.0
        local grip = clamp01((g.grip ~= nil) and g.grip or (isWindup and 0.9 or 0.18))
        local heat = clamp01((g.heat ~= nil) and g.heat or (isVuln and 0 or (isP3 and 0.9 or (isEnraged and 0.6 or 0.28))))
        local pose, spread, curl = resolveHandPose(g, e, isLeft, isVuln, grip)

        -- 0. Motion smear / afterimage trail during fast strikes (only in real world render)
        if allowEffects then
          drawHandTrail(g, pal, isVuln)
        end

        -- 1. Impact burst flash anchored directly to the striking porcelain hand
        local strikeThis = isImpacting and (
          (impSkill == "EPICENTER_SURGE") or (impSkill == "FISSURE_SLAM") or (impSkill == "CHARGE_STOP")
          or (impSkill == "CROSS_SLASH") or (impSkill == "PILLAR_PULL")
          or (impSkill == "TECTONIC_SLAM" and ((e.impactHand or 1) >= 0) ~= isLeft)
        )
        if strikeThis and impProg > 0.08 then
          local flashR = 28 + (1 - impProg) * 34
          local fl = SHARED.impactFlashDyn
          fl.colors[1][4] = 0.80 * impProg
          fl.colors[2][4] = 0.52 * impProg
          fl.colors[3][4] = 0
          vg.setFillGradient(setRad(fl, gx, gy + 12, 2, gx, gy + 12, flashR))
          vg.fillEllipse(gx, gy + 12, flashR, flashR * 0.52, 0, 20)
          vg.setFillGradient(nil)
        end

        -- 2. Pose internal orientation (canonical: +X outward, -X medial) + optional world aim lock
        local pRot = 0
        if pose == "DORSAL" then pRot = 0.74
        elseif pose == "PALM_UP" then pRot = -0.14
        elseif pose == "CHANNEL" then pRot = -0.25
        end
        local finalRot, pRotWeight = computeFinalHandRot(pose, handRot, g.rotWorld, g.rotWorldMix, isLeft, faceSign)
        pRot = pRot * pRotWeight

        -- 3. Convert world-body wrist inertia lag into the pose's exact local frame (clamped ±5.5 px)
        local rawLagX = max(-5.5, min(5.5, g.wristLagX or 0))
        local rawLagY = max(-5.5, min(5.5, g.wristLagY or 0))
        local ch, sh = cos(finalRot), sin(finalRot)
        local cp, sp = cos(pRot), sin(pRot)
        local lx1 = (rawLagX * ch + rawLagY * sh) * sign
        local ly1 = -rawLagX * sh + rawLagY * ch
        local locLagX =  lx1 * cp + ly1 * sp
        local locLagY = -lx1 * sp + ly1 * cp

        vg.push()
        vg.translate(gx, gy)
        if handScale ~= 1.0 then vg.scale(handScale, handScale) end
        vg.rotate(finalRot)
        if isLeft then vg.scale(-1, 1) end
        if pRot ~= 0 then vg.rotate(pRot) end

        if pose == "DORSAL" then
          drawDorsalPose(spread, curl, locLagX, locLagY, gr, pal, heat, isVuln, rf)
        elseif pose == "PALM_UP" then
          drawPalmUpPose(spread, curl, locLagX, locLagY, gr, pal, heat, isVuln, rf)
        elseif pose == "FIST" then
          drawFistPose(spread, curl, locLagX, locLagY, gr, pal, heat, isVuln, rf)
        elseif pose == "CLAP_FLAT" then
          drawClapFlatPose(spread, curl, locLagX, locLagY, gr, pal, heat, isVuln, rf)
        elseif pose == "CHANNEL" then
          drawChannelPose(spread, curl, locLagX, locLagY, gr, pal, heat, isVuln, rf)
        elseif pose == "CLAW_RAKE" then
          drawClawRakePose(spread, curl, locLagX, locLagY, gr, pal, heat, isVuln, rf)
        elseif pose == "POINT_CAST" then
          drawPointCastPose(spread, curl, locLagX, locLagY, gr, pal, heat, isVuln, rf)
        elseif pose == "GROUND_GRIP" then
          drawGroundGripPose(spread, curl, locLagX, locLagY, gr, pal, heat, isVuln, rf)
        else
          drawLimpPose(spread, curl, locLagX, locLagY, gr, pal, heat, isVuln, rf)
        end

        -- 4. Subtle fingertip micro-sparks ONLY during windup, impact, P3, or high heat
        --    (strictly ZERO sparks and ZERO halos in clean P1 / P2 idle!)
        if (not isVuln) and (isWindup or isImpacting or isP3 or heat > 0.78) then
          local ux1 = -sin(finalRot) * sign
          local uy1 = -cos(finalRot)
          local upX =  ux1 * cp + uy1 * sp
          local upY = -ux1 * sp + uy1 * cp
          local nSparks = (isWindup or isImpacting) and 2 or 1
          for k = 0, nSparks - 1 do
            local phase = (fCount * 0.048 + k * 0.53 + sIdx * 0.29) % 1
            local slot = ((sIdx * 2 + k + (isP3 and 1 or 0)) % 5) + 1
            local drift = phase * 11.0
            local sx = TIP_X[slot] + upX * drift + sin(fCount * 0.16 + k * 2.1 + sIdx) * 1.6
            local sy = TIP_Y[slot] + upY * drift
            local r = max(0.85, 1.45 * (1 - phase * 0.55))
            vg.push()
            vg.mulAlpha(max(0, (1 - phase) * 0.85))
            vg.setFillColor(phase < 0.35 and pal.clawHi or pal.clawLit)
            vg.fillCircle(sx, sy, r, 6)
            vg.pop()
          end
        end

        vg.pop()
        if fadeHand then
          vg.pop()
        end
      end
    end
  end

  -- 5. Central shockwave flash & crisp expanding ring between live hands on SEISMIC_CLAP (front/single pass only)
  if passMode ~= "behind" and isImpacting and impSkill == "SEISMIC_CLAP" and impProg > 0.08 then
    local mx, my = (lcx + rcx) * 0.5, (lcy + rcy) * 0.5
    local flashR = 34 + (1 - impProg) * 38
    local fl = SHARED.impactFlashDyn
    fl.colors[1][4] = 0.88 * impProg
    fl.colors[2][4] = 0.58 * impProg
    fl.colors[3][4] = 0
    vg.setFillGradient(setRad(fl, mx, my, 2, mx, my, flashR))
    vg.fillCircle(mx, my, flashR, 24)
    vg.setFillGradient(nil)
    local ringR = 14 + (1 - impProg) * 56
    vg.push()
    vg.mulAlpha(impProg * 0.92)
    vg.setStrokeColor(pal.circuitCore)
    vg.setLineWidth(1.6 + impProg * 2.2)
    vg.strokeCircle(mx, my, ringR, 28)
    vg.pop()
  end
end

return M
