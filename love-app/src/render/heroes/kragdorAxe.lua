-- Kragdor Nordic Axe model (holster, orbiting blades, preview).
local vg = require("src.render.vg")

local M = {}

function M.draw(cCol, opts)
  cCol = cCol or {}
  opts = opts or {}
  local isEvolved = opts.isEvolved == true
  local isBerserk = opts.isBerserk == true

  local axeSteel = isEvolved and "#b84a16" or (cCol.axeSteel or "#7f8c8d")
  local axeSteelLight = isEvolved and "#ff9f43" or (cCol.axeSteelLight or "#b2bec3")
  local axeEdge = isEvolved and "#fff1b8" or (cCol.axeEdge or "#f1c40f")
  local axeWood = cCol.axeWood or "#3d271d"
  local ironCol = cCol.iron or "#47535e"
  local brassCol = cCol.brass or "#f39c12"
  local leatherDark = cCol.leatherDark or "#1a120e"

  vg.push()
  vg.setFillColor(axeWood)
  vg.fillRect(-2, -6, 4, 32)
  vg.setStrokeColor(leatherDark)
  vg.setLineWidth(1)
  vg.beginPath()
  vg.moveTo(-2, 3); vg.lineTo(2, 6)
  vg.moveTo(-2, 11); vg.lineTo(2, 14)
  vg.moveTo(-2, 19); vg.lineTo(2, 22)
  vg.stroke()

  vg.setFillColor(ironCol); vg.fillRect(-2.5, 25, 5, 3.5)
  vg.setFillColor(brassCol); vg.fillRect(-1.5, 26, 3, 1.5)

  vg.setFillColor(axeSteel)
  vg.beginPath()
  vg.moveTo(-2, -6)
  vg.lineTo(-13, -15)
  vg.lineTo(-17, -8)
  vg.quadraticCurveTo(-14, 2, -18, 10, 10)
  vg.lineTo(-12, 6)
  vg.lineTo(-2, 0)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(ironCol); vg.setLineWidth(1.2); vg.stroke()

  vg.setFillColor(axeSteelLight)
  vg.fillPolygon({ { -5, -6 }, { -12, -13 }, { -11, 4 }, { -5, 0 } })

  vg.setStrokeColor(axeEdge); vg.setLineWidth(1.8)
  vg.beginPath()
  vg.moveTo(-13, -15); vg.lineTo(-17, -8); vg.quadraticCurveTo(-14, 2, -18, 10, 10)
  vg.stroke()

  vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.0)
  vg.polyline({ { -14, -11 }, { -15, -4 } })

  if isEvolved or isBerserk then
    vg.setStrokeColor(isBerserk and "#ff7675" or "#f39c12")
    vg.setLineWidth(1.2)
    vg.polyline({ { -10, -7 }, { -7, -4 }, { -10, -1 } })
  end
  vg.pop()
end

return M
