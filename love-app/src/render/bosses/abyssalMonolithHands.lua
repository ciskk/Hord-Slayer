-- Boss 2: Ignis Lithos, o Monólito Abissal — Arms, Pauldrons & Clawed Hands Module
-- Zero-GC module extracted from abyssalMonolithRenderer.lua (Fase 0).
-- Isolated cleanly so Fase 4 can swap in the floating porcelain hands without touching core orchestration.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.abyssalMonolithMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt
local abs = math.abs
local max = math.max
local min = math.min
local atan2 = math.atan2

local ARM_L1 = mats.ARM_L1
local ARM_L2 = mats.ARM_L2
local SHARED = mats.SHARED
local clamp01 = mats.clamp01
local setRad = mats.setRad
local selectPalette = mats.selectPalette
local drawSculptedSlab = mats.drawSculptedSlab
local POLY_SLAB = mats.POLY.SLAB
local POLY_QUAD = mats.POLY.QUAD
local POLY_PAULDRON = mats.POLY.PAULDRON

M.DEFAULT_GAUNTLETS = {
  left  = { x = -80, y = 26, lift = 0, rot = 0.08,  grip = 0.18, heat = 0.3 },
  right = { x = 80,  y = 26, lift = 0, rot = -0.08, grip = 0.18, heat = 0.3 },
}

M.GAUNTLETS_RISE = {
  left  = { x = -82, y = 20, lift = 0, rot = -0.25, grip = 0.30, heat = 0.7 },
  right = { x = 82,  y = 20, lift = 0, rot = 0.25,  grip = 0.30, heat = 0.7 },
}

M.GAUNTLETS_READY = {
  left  = { x = -80, y = 26, lift = 0, rot = 0.08,  grip = 0.22, heat = 0.6 },
  right = { x = 80,  y = 26, lift = 0, rot = -0.08, grip = 0.22, heat = 0.6 },
}

M.GAUNTLETS_SLAM = {
  left  = { x = -78, y = 26, lift = 0, rot = 0.18,  grip = 0.92, heat = 0.95 },
  right = { x = 78,  y = 26, lift = 0, rot = -0.18, grip = 0.92, heat = 0.95 },
}

local FINGER_DEFS = {
  { baseX = -9.5, baseY = 9,  baseAng = -0.52, p1Len = 8,  p2Len = 7, thick = 4.2 },
  { baseX = -3.0, baseY = 11, baseAng = -0.15, p1Len = 10, p2Len = 9, thick = 4.4 },
  { baseX =  3.8, baseY = 11, baseAng =  0.12, p1Len = 10, p2Len = 9, thick = 4.3 },
  { baseX = 10.0, baseY = 8,  baseAng =  0.46, p1Len = 8,  p2Len = 7, thick = 4.0 },
}

-- Analytic 2-bone IK solver with outward pole target (same proven math as kragdor.lua)
local function solveElbowToward(sx, sy, hx, hy, l1, l2, poleX, poleY)
  local dx = hx - sx
  local dy = hy - sy
  local dRaw = sqrt(dx * dx + dy * dy)
  if dRaw < 1e-4 then return sx + l1 * 0.5, sy + l1 * 0.5 end
  local maxReach = l1 + l2 - 0.5
  local minReach = abs(l1 - l2) + 0.5
  local d = min(maxReach, max(minReach, dRaw))
  local ux, uy = dx / dRaw, dy / dRaw
  local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
  local hSq = l1 * l1 - a * a
  local h = (hSq > 0) and sqrt(hSq) or 0
  local e1x, e1y = sx + ux * a - uy * h, sy + uy * a + ux * h
  local e2x, e2y = sx + ux * a + uy * h, sy + uy * a - ux * h
  local d1 = (e1x - poleX) ^ 2 + (e1y - poleY) ^ 2
  local d2 = (e2x - poleX) ^ 2 + (e2y - poleY) ^ 2
  if d1 <= d2 then return e1x, e1y end
  return e2x, e2y
end

-- Layered diagonal-scale stone arm segment along bone (3 sculpted overlapping slabs!)
local function drawScaledArmSegment(x0, y0, x1, y1, wBase, wTip, sign, pal, gr, isVuln, heat)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 4 then return end
  local ang = atan2(dy, dx)

  vg.push(); vg.translate(x0, y0); vg.rotate(ang)

  -- Internal glowing magma joint core beneath stone plates
  if not isVuln then
    vg.setStrokeColor(pal.seam); vg.setLineWidth(8 + heat * 3)
    vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(len, 0); vg.stroke()
    vg.setStrokeColor(heat > 0.72 and pal.hot or pal.glow); vg.setLineWidth(3.4 + heat * 1.4); vg.stroke()
  else
    vg.setStrokeColor(pal.seam); vg.setLineWidth(6)
    vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(len, 0); vg.stroke()
  end

  -- Three overlapping diagonal basalt armor bands wrapping the arm (reference texture!)
  for k = 0, 2 do
    local t0 = (k / 3) * len - 5
    local t1 = ((k + 1) / 3) * len + 5
    local wk0 = wBase + (wTip - wBase) * (k / 3)
    local wk1 = wBase + (wTip - wBase) * ((k + 1) / 3)
    local skew = sign * 3.6
    POLY_QUAD[1], POLY_QUAD[2] = t0, -wk0
    POLY_QUAD[3], POLY_QUAD[4] = t1, -wk1 + skew * 0.20
    POLY_QUAD[5], POLY_QUAD[6] = t1 - skew, wk1
    POLY_QUAD[7], POLY_QUAD[8] = t0 - skew, wk0
    local gSlab = (k == 0) and gr.lit or ((k == 1) and gr.mid or gr.shade)
    drawSculptedSlab(POLY_QUAD, gSlab, t0, -wk0, t1, wk1, pal, 2.3, 1, 3, 0, 2.4)
    -- Subtle glowing magma seam recessed inside overlapping band edge
    if not isVuln and k < 2 then
      vg.setStrokeColor(heat > 0.70 and pal.hot or pal.glow); vg.setLineWidth(1.3)
      vg.beginPath(); vg.moveTo(t1 - 2, -wk1 * 0.65); vg.lineTo(t1 - skew + 1, wk1 * 0.65); vg.stroke()
    end
  end

  vg.pop()
end

-- High Twin-Crested Pauldrons + Wide-Set 2-Bone IK Arms + Heavy Clawed Stone Hands
function M.drawLayeredIKArms(e, bob, fc, isVuln, isEnraged, isP3, isWindup, splitPx, shrug, twistX, overrideGauntlets)
  local gauntlets = overrideGauntlets or e.gauntlets or M.DEFAULT_GAUNTLETS
  local pal, gr = selectPalette(isVuln, isEnraged, isP3)
  local isImpacting = (overrideGauntlets == nil) and ((e.impactTimer or 0) > 0)
  local impSkill = e.impactSkill
  local impProg = isImpacting and clamp01((e.impactTimer or 0) / max(1, e.impactMaxTimer or 18)) or 0

  for sIdx = 1, 2 do
    local isLeft = (sIdx == 1)
    local g = isLeft and gauntlets.left or gauntlets.right
    if g then
      local sign = isLeft and -1 or 1
      local liftY = g.lift or 0
      local grip = clamp01((g.grip ~= nil) and g.grip or (isWindup and 0.9 or 0.18))
      local heat = clamp01((g.heat ~= nil) and g.heat or (isVuln and 0 or (isP3 and 0.9 or (isEnraged and 0.6 or 0.3))))

      -- Wide shoulder anchor + wide outward IK pole target (creates bold negative space beside waist!)
      local shX = sign * (46 + splitPx * 0.50) + twistX * 0.25
      local shY = -22 + bob + shrug
      local gx = g.x or (sign * 80)
      local gy = (g.y or 26) + bob - liftY
      local wristX = gx
      local wristY = gy - 12

      local poleX = sign * 126 + twistX * 0.25
      local poleY = -4 + bob + shrug * 0.5
      local elX, elY = solveElbowToward(shX, shY, wristX, wristY, ARM_L1, ARM_L2, poleX, poleY)

      -- 1. Impact burst flash under striking fist
      local strikeThis = isImpacting and (
        (impSkill == "EPICENTER_SURGE") or (impSkill == "FISSURE_SLAM") or (impSkill == "CHARGE_STOP")
        or (impSkill == "TECTONIC_SLAM" and ((e.impactHand or 1) >= 0) ~= isLeft)
      )
      if strikeThis and impProg > 0.08 then
        local flashR = 28 + (1 - impProg) * 34
        local fl = SHARED.impactFlashDyn
        fl.colors[1][4] = 0.80 * impProg; fl.colors[2][4] = 0.52 * impProg; fl.colors[3][4] = 0
        vg.setFillGradient(setRad(fl, gx, gy + 16, 2, gx, gy + 16, flashR))
        vg.fillEllipse(gx, gy + 16, flashR, flashR * 0.52, 0, 20); vg.setFillGradient(nil)
      end

      -- 2. Sculpted upper arm & forearm wrapped in diagonal basalt bands
      drawScaledArmSegment(shX, shY, elX, elY, 15.5, 13.0, sign, pal, gr, isVuln, heat)
      drawScaledArmSegment(elX, elY, wristX, wristY, 13.5, 11.2, -sign, pal, gr, isVuln, heat)

      -- Sculpted hexagonal basalt elbow armor cap centered tightly on joint (zero black offset bump!)
      if not isVuln then
        vg.setFillGradient(setRad(gr.eye, elX, elY, 1, elX, elY, 10.5))
        vg.fillCircle(elX, elY, 10.5, 12); vg.setFillGradient(nil)
      end
      POLY_SLAB[1], POLY_SLAB[2] = elX - 10, elY - 4
      POLY_SLAB[3], POLY_SLAB[4] = elX - 2,  elY - 12
      POLY_SLAB[5], POLY_SLAB[6] = elX + 10, elY - 6
      POLY_SLAB[7], POLY_SLAB[8] = elX + 9,  elY + 7
      POLY_SLAB[9], POLY_SLAB[10] = elX - 4, elY + 11
      drawSculptedSlab(POLY_SLAB, isLeft and gr.lit or gr.mid, elX - 10, elY - 12, elX + 10, elY + 11, pal, 2.2, 1, 3, 0, 2.0)

      -- 3. Iconic High Twin-Crested Stepped Pauldrons rising boldly over shoulders
      -- Outer tall spire blade overlapping upper deltoid cleanly
      POLY_PAULDRON[1], POLY_PAULDRON[2] = shX + sign * 15, shY - 36
      POLY_PAULDRON[3], POLY_PAULDRON[4] = shX + sign * 30, shY + 12
      POLY_PAULDRON[5], POLY_PAULDRON[6] = shX + sign * 6,  shY + 20
      POLY_PAULDRON[7], POLY_PAULDRON[8] = shX - sign * 2,  shY - 12
      drawSculptedSlab(POLY_PAULDRON, isLeft and gr.lit or gr.mid, shX - sign * 2, shY - 36, shX + sign * 30, shY + 20, pal, 2.5, 1, 7, sign * 1.5, 3.0)
      -- Inner stepped crest blade (rises snugly beside obelisk neck!)
      POLY_PAULDRON[1], POLY_PAULDRON[2] = shX + sign * 2,  shY - 35
      POLY_PAULDRON[3], POLY_PAULDRON[4] = shX + sign * 14, shY + 4
      POLY_PAULDRON[5], POLY_PAULDRON[6] = shX - sign * 11, shY + 15
      POLY_PAULDRON[7], POLY_PAULDRON[8] = shX - sign * 14, shY - 16
      drawSculptedSlab(POLY_PAULDRON, isLeft and gr.mid or gr.shade, shX - sign * 14, shY - 35, shX + sign * 14, shY + 15, pal, 2.4, 1, 7, 0, 2.8)
      -- Subtle magma seam recessed between stepped crests
      if not isVuln then
        vg.setStrokeColor(heat > 0.72 and pal.hot or pal.glow); vg.setLineWidth(1.5)
        vg.beginPath(); vg.moveTo(shX + sign * 4, shY - 22); vg.lineTo(shX + sign * 9, shY + 4); vg.stroke()
      end

      -- 4. Massive Clawed Stone Hand (4 thick tapered stone claws with obsidian tips)
      vg.push(); vg.translate(gx, gy); vg.rotate(g.rot or 0)
      -- Palm/backplate wedge
      POLY_QUAD[1], POLY_QUAD[2] = -14, -12
      POLY_QUAD[3], POLY_QUAD[4] = 14, -12
      POLY_QUAD[5], POLY_QUAD[6] = 16, 8
      POLY_QUAD[7], POLY_QUAD[8] = -16, 8
      drawSculptedSlab(POLY_QUAD, isLeft and gr.lit or gr.mid, -16, -12, 16, 8, pal, 2.5, 1, 3, 0, 2.5)
      if not isVuln then
        vg.setStrokeColor(grip > 0.65 and pal.core or pal.glow); vg.setLineWidth(grip > 0.65 and 2.5 or 1.6)
        vg.beginPath(); vg.moveTo(-11, 4); vg.lineTo(0, 7); vg.lineTo(11, 4); vg.stroke()
      end

      for fi = 1, #FINGER_DEFS do
        local f = FINGER_DEFS[fi]
        local bx, by = f.baseX, f.baseY
        local splay = (1 - grip) * (f.baseAng * 0.65)
        local angP1 = f.baseAng + splay + grip * 0.45 * (bx < 0 and 1 or -1)
        local jx = bx + sin(angP1) * f.p1Len
        local jy = by + cos(angP1) * f.p1Len
        local distLen = f.p2Len * (1 - grip * 0.30)
        local tipX = jx + sin(angP1 * 0.7) * distLen
        local tipY = jy + cos(angP1 * 0.7) * distLen

        POLY_QUAD[1], POLY_QUAD[2] = bx - f.thick * 0.5, by
        POLY_QUAD[3], POLY_QUAD[4] = bx + f.thick * 0.5, by
        POLY_QUAD[5], POLY_QUAD[6] = jx + f.thick * 0.38, jy
        POLY_QUAD[7], POLY_QUAD[8] = jx - f.thick * 0.38, jy
        drawSculptedSlab(POLY_QUAD, gr.mid, bx - 3, by, jx + 3, jy, pal, 1.9)

        vg.setFillColor(pal.dark); vg.setStrokeColor(pal.ink); vg.setLineWidth(1.9)
        vg.beginPath()
        vg.moveTo(jx - f.thick * 0.36, jy); vg.lineTo(jx + f.thick * 0.36, jy); vg.lineTo(tipX, tipY)
        vg.closePath(); vg.fill(); vg.stroke()

        if not isVuln and (heat > 0.55 or isEnraged or isP3 or isWindup) then
          vg.setFillColor((isP3 or grip > 0.8) and pal.core or pal.hot)
          vg.fillCircle(tipX, tipY, 1.7, 8)
        end
      end

      vg.pop()
    end
  end

  if isImpacting and impSkill == "SEISMIC_CLAP" and impProg > 0.08 then
    local flashR = 34 + (1 - impProg) * 38
    local fl = SHARED.impactFlashDyn
    fl.colors[1][4] = 0.88 * impProg; fl.colors[2][4] = 0.58 * impProg; fl.colors[3][4] = 0
    vg.setFillGradient(setRad(fl, 0, 16 + bob, 2, 0, 16 + bob, flashR))
    vg.fillCircle(0, 16 + bob, flashR, 24); vg.setFillGradient(nil)
  end
end

return M
