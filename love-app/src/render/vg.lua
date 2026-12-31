-- GPU Vector Graphics Engine (Canvas2D-compatible immediate API on OpenGL + GLSL gradients + Stencil).
local math_cos = math.cos
local math_sin = math.sin
local math_abs = math.abs
local math_sqrt = math.sqrt
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_atan2 = math.atan2
local math_pi = math.pi
local TAU = math_pi * 2

local vg = {}

local gradShader = nil
local colorCache = {}
local MAX_STACK = 64
local activeShader = nil
local activeLineJoin = "miter"
local activeLineWidth = -1
local activeBlendMode = "alpha"

local function setVgShader(s)
  if activeShader ~= s then
    activeShader = s
    if s then
      love.graphics.setShader(s)
    else
      love.graphics.setShader()
    end
  end
end

local function setVgLineJoin(j)
  if activeLineJoin ~= j then
    activeLineJoin = j
    love.graphics.setLineJoin(j)
  end
end

local function setVgLineWidth(w)
  if math_abs(activeLineWidth - w) > 1e-4 then
    activeLineWidth = w
    love.graphics.setLineWidth(w)
  end
end

local function normalizeBlendMode(mode)
  if mode == "lighter" or mode == "add" then
    return "add"
  elseif mode == "multiply" then
    return "multiply"
  elseif mode == "screen" then
    return "screen"
  elseif mode == "replace" then
    return "replace"
  else
    return "alpha"
  end
end

local function setVgBlendMode(mode)
  local norm = normalizeBlendMode(mode)
  if activeBlendMode ~= norm then
    activeBlendMode = norm
    if norm == "multiply" then
      love.graphics.setBlendMode("multiply", "premultiplied")
    elseif norm == "add" then
      love.graphics.setBlendMode("add", "alphamultiply")
    elseif norm == "screen" then
      love.graphics.setBlendMode("screen", "alphamultiply")
    elseif norm == "replace" then
      love.graphics.setBlendMode("replace", "alphamultiply")
    else
      love.graphics.setBlendMode("alpha", "alphamultiply")
    end
  end
end

local function setLoveColorForBlend(r, g, b, a, blendMode)
  local effA = math_max(0, math_min(1, a or 1))
  if blendMode == "multiply" then
    -- Canvas2D / CSS multiply blends toward white (identity 1,1,1) as alpha -> 0
    local mr = 1 - effA + (r or 1) * effA
    local mg = 1 - effA + (g or 1) * effA
    local mb = 1 - effA + (b or 1) * effA
    love.graphics.setColor(mr, mg, mb, 1)
  else
    love.graphics.setColor(r or 1, g or 1, b or 1, effA)
  end
end

-- Preallocated state stack
local stack = {}
for i = 1, MAX_STACK do
  stack[i] = {
    a = 1, b = 0, c = 0, d = 1, tx = 0, ty = 0,
    alpha = 1,
    fr = 1, fg = 1, fb = 1, fa = 1,
    sr = 1, sg = 1, sb = 1, sa = 1,
    lineWidth = 1,
    lineCap = "butt",
    lineJoin = "miter",
    lineDash = nil,
    lineDashOffset = 0,
    shadowBlur = 0,
    shadowR = 0, shadowG = 0, shadowB = 0, shadowA = 0,
    shadowOffsetX = 0, shadowOffsetY = 0,
    blendMode = "alpha",
    fillGrad = nil,
    strokeGrad = nil
  }
end
local sp = 1

-- Preallocated path buffers (supports multiple subpaths)
local subPaths = {}
local subCount = 0
local curPts = nil
local curClosed = false
local stencilDepth = 0
local inStencilPass = false
local stencilDrew = false

-- Reusable working buffers
local workPts = {}
local cleanScratch = {}
local closedPtsScratch = {}
local convexPts = {}
local capPts = {}
local joinPts = {}
local dashPts = {}
local dashSegmentScratch = {}
local shadowPts = {}

local function parseColorString(str)
  if type(str) == "table" then
    return str[1] or 1, str[2] or 1, str[3] or 1, str[4] ~= nil and str[4] or 1
  end
  local cached = colorCache[str]
  if cached then
    return cached[1], cached[2], cached[3], cached[4]
  end
  local r, g, b, a = 1, 1, 1, 1
  if type(str) == "string" then
    if str:sub(1, 1) == "#" then
      local hex = str:sub(2)
      if #hex == 3 then
        r = tonumber(hex:sub(1, 1), 16) / 15
        g = tonumber(hex:sub(2, 2), 16) / 15
        b = tonumber(hex:sub(3, 3), 16) / 15
      elseif #hex == 6 then
        r = tonumber(hex:sub(1, 2), 16) / 255
        g = tonumber(hex:sub(3, 4), 16) / 255
        b = tonumber(hex:sub(5, 6), 16) / 255
      elseif #hex == 8 then
        r = tonumber(hex:sub(1, 2), 16) / 255
        g = tonumber(hex:sub(3, 4), 16) / 255
        b = tonumber(hex:sub(5, 6), 16) / 255
        a = tonumber(hex:sub(7, 8), 16) / 255
      end
    else
      local mr, mg, mb, ma = str:match("rgba?%s*%(%s*([%deE%.%+%-]+)%s*,%s*([%deE%.%+%-]+)%s*,%s*([%deE%.%+%-]+)%s*,?%s*([%deE%.%+%-]*)%s*%)")
      if mr then
        r = (tonumber(mr) or 255) / 255
        g = (tonumber(mg) or 255) / 255
        b = (tonumber(mb) or 255) / 255
        a = (ma ~= "" and tonumber(ma)) or 1
      end
    end
  end
  colorCache[str] = { r, g, b, a }
  return r, g, b, a
end

function vg.hex(str, alphaMul)
  local r, g, b, a = parseColorString(str)
  if alphaMul then a = a * alphaMul end
  return r, g, b, a
end

function vg.init()
  if not gradShader then
    gradShader = love.graphics.newShader("src/render/shaders/gradient.glsl")
  end
  love.graphics.setLineStyle("smooth")
  setVgBlendMode("alpha")
  return gradShader
end

function vg.getShader()
  return gradShader
end

local function resetStateSlot(st)
  st.a, st.b, st.c, st.d, st.tx, st.ty = 1, 0, 0, 1, 0, 0
  st.alpha = 1
  st.fr, st.fg, st.fb, st.fa = 1, 1, 1, 1
  st.sr, st.sg, st.sb, st.sa = 1, 1, 1, 1
  st.lineWidth = 1
  st.lineCap = "butt"
  st.lineJoin = "miter"
  st.lineDash = nil
  st.lineDashOffset = 0
  st.shadowBlur = 0
  st.shadowR, st.shadowG, st.shadowB, st.shadowA = 0, 0, 0, 0
  st.shadowOffsetX, st.shadowOffsetY = 0, 0
  st.blendMode = "alpha"
  st.fillGrad = nil
  st.strokeGrad = nil
end

function vg.reset()
  sp = 1
  resetStateSlot(stack[1])
  subCount = 0
  curPts = nil
  stencilDepth = 0
  inStencilPass = false
  stencilDrew = false
  activeShader = nil
  activeLineJoin = "miter"
  activeLineWidth = -1
  activeBlendMode = "alpha"
  love.graphics.setShader()
  love.graphics.setStencilTest()
  love.graphics.setLineJoin("miter")
  love.graphics.setLineStyle("smooth")
  love.graphics.setBlendMode("alpha", "alphamultiply")
end

-- Resets ONLY the current top-of-stack VG state without touching outer stack/stencil depth.
function vg.setIdentity()
  resetStateSlot(stack[sp])
  subCount = 0
  curPts = nil
  activeShader = nil
  activeLineJoin = "miter"
  activeLineWidth = -1
  love.graphics.setShader()
  love.graphics.setLineJoin("miter")
  love.graphics.setLineStyle("smooth")
  setVgBlendMode("alpha")
end

function vg.push()
  if sp >= MAX_STACK then error("vg state stack overflow") end
  local prev = stack[sp]
  sp = sp + 1
  local nxt = stack[sp]
  nxt.a, nxt.b, nxt.c, nxt.d, nxt.tx, nxt.ty = prev.a, prev.b, prev.c, prev.d, prev.tx, prev.ty
  nxt.alpha = prev.alpha
  nxt.fr, nxt.fg, nxt.fb, nxt.fa = prev.fr, prev.fg, prev.fb, prev.fa
  nxt.sr, nxt.sg, nxt.sb, nxt.sa = prev.sr, prev.sg, prev.sb, prev.sa
  nxt.lineWidth = prev.lineWidth
  nxt.lineCap = prev.lineCap
  nxt.lineJoin = prev.lineJoin
  nxt.lineDash = prev.lineDash
  nxt.lineDashOffset = prev.lineDashOffset
  nxt.shadowBlur = prev.shadowBlur
  nxt.shadowR, nxt.shadowG, nxt.shadowB, nxt.shadowA = prev.shadowR, prev.shadowG, prev.shadowB, prev.shadowA
  nxt.shadowOffsetX, nxt.shadowOffsetY = prev.shadowOffsetX, prev.shadowOffsetY
  nxt.blendMode = prev.blendMode
  nxt.fillGrad = prev.fillGrad
  nxt.strokeGrad = prev.strokeGrad
end

function vg.pop()
  if sp <= 1 then return end
  sp = sp - 1
  setVgBlendMode(stack[sp].blendMode)
end

function vg.getStackDepth()
  return sp, stencilDepth
end

function vg.translate(x, y)
  local st = stack[sp]
  st.tx = st.a * x + st.c * y + st.tx
  st.ty = st.b * x + st.d * y + st.ty
end

function vg.rotate(rad)
  local st = stack[sp]
  local cs = math_cos(rad)
  local sn = math_sin(rad)
  local a, b, c, d = st.a, st.b, st.c, st.d
  st.a = a * cs + c * sn
  st.b = b * cs + d * sn
  st.c = -a * sn + c * cs
  st.d = -b * sn + d * cs
end

function vg.scale(sx, sy)
  sy = sy or sx
  local st = stack[sp]
  st.a = st.a * sx
  st.b = st.b * sx
  st.c = st.c * sy
  st.d = st.d * sy
end

function vg.transform(a2, b2, c2, d2, e2, f2)
  local st = stack[sp]
  local a1, b1, c1, d1, tx1, ty1 = st.a, st.b, st.c, st.d, st.tx, st.ty
  st.a = a1 * a2 + c1 * b2
  st.b = b1 * a2 + d1 * b2
  st.c = a1 * c2 + c1 * d2
  st.d = b1 * c2 + d1 * d2
  st.tx = a1 * e2 + c1 * f2 + tx1
  st.ty = b1 * e2 + d1 * f2 + ty1
end

local function xform(x, y)
  local st = stack[sp]
  return st.a * x + st.c * y + st.tx, st.b * x + st.d * y + st.ty
end

function vg.transformPoint(x, y)
  return xform(x, y)
end

local vgDrawTransform = love.math.newTransform()

function vg.syncGraphicsState()
  activeShader = love.graphics.getShader()
  activeLineJoin = love.graphics.getLineJoin()
  activeLineWidth = love.graphics.getLineWidth()
  activeBlendMode = nil
end

function vg.drawCanvas(drawable, ox, oy, sx, sy)
  local st = stack[sp]
  local lg = love.graphics
  setVgShader(nil)
  vgDrawTransform:setMatrix(
    "row",
    st.a, st.c, 0, st.tx,
    st.b, st.d, 0, st.ty,
    0,    0,    1, 0,
    0,    0,    0, 1
  )
  local effA = st.alpha
  lg.push()
  lg.applyTransform(vgDrawTransform)
  if st.blendMode == "add" or st.blendMode == "lighter" then
    lg.setBlendMode("add", "premultiplied")
  else
    lg.setBlendMode("alpha", "premultiplied")
  end
  lg.setColor(effA, effA, effA, effA)
  lg.draw(drawable, 0, 0, 0, sx or 1, sy or 1, ox or 0, oy or 0)
  lg.pop()
  activeBlendMode = nil
  setVgBlendMode(st.blendMode)
end

local function computeInverseMatrix(st)
  local ltx, lty = love.graphics.transformPoint(0, 0)
  local lx1, ly1 = love.graphics.transformPoint(1, 0)
  local lx2, ly2 = love.graphics.transformPoint(0, 1)
  local la, lb = lx1 - ltx, ly1 - lty
  local lc, ld = lx2 - ltx, ly2 - lty

  local ta = la * st.a + lc * st.b
  local tb = lb * st.a + ld * st.b
  local tc = la * st.c + lc * st.d
  local td = lb * st.c + ld * st.d
  local ttx = la * st.tx + lc * st.ty + ltx
  local tty = lb * st.tx + ld * st.ty + lty

  local det = ta * td - tb * tc
  if math_abs(det) < 1e-10 then
    return 1, 0, 0, 0, 1, 0
  end
  local invDet = 1 / det
  local ia = td * invDet
  local ic = -tc * invDet
  local ib = -tb * invDet
  local id = ta * invDet
  local itx = -(ia * ttx + ic * tty)
  local ity = -(ib * ttx + id * tty)
  return ia, ic, itx, ib, id, ity
end

function vg.setAlpha(a)
  stack[sp].alpha = math_max(0, math_min(1, a or 1))
end

function vg.getAlpha()
  return stack[sp].alpha
end

function vg.mulAlpha(factor)
  stack[sp].alpha = stack[sp].alpha * (factor or 1)
end

function vg.setFillColor(r, g, b, a)
  local st = stack[sp]
  st.fillGrad = nil
  if type(r) == "table" then
    st.fr = r[1] or 1
    st.fg = r[2] or 1
    st.fb = r[3] or 1
    st.fa = (r[4] ~= nil) and r[4] or 1
    if type(g) == "number" then st.fa = st.fa * g end
  elseif type(r) == "string" then
    st.fr, st.fg, st.fb, st.fa = parseColorString(r)
    if type(g) == "number" then st.fa = st.fa * g end
  else
    st.fr, st.fg, st.fb, st.fa = r or 1, g or 1, b or 1, a ~= nil and a or 1
  end
end

function vg.getFillColor()
  local st = stack[sp]
  return st.fr, st.fg, st.fb, st.fa
end

function vg.setStrokeColor(r, g, b, a)
  local st = stack[sp]
  st.strokeGrad = nil
  if type(r) == "table" then
    st.sr = r[1] or 1
    st.sg = r[2] or 1
    st.sb = r[3] or 1
    st.sa = (r[4] ~= nil) and r[4] or 1
    if type(g) == "number" then st.sa = st.sa * g end
  elseif type(r) == "string" then
    st.sr, st.sg, st.sb, st.sa = parseColorString(r)
    if type(g) == "number" then st.sa = st.sa * g end
  else
    st.sr, st.sg, st.sb, st.sa = r or 1, g or 1, b or 1, a ~= nil and a or 1
  end
end

function vg.getStrokeColor()
  local st = stack[sp]
  return st.sr, st.sg, st.sb, st.sa
end

function vg.setLineWidth(w)
  stack[sp].lineWidth = w or 1
end

function vg.setLineCap(cap)
  if cap == "round" or cap == "square" or cap == "butt" then
    stack[sp].lineCap = cap
  else
    stack[sp].lineCap = "butt"
  end
end

function vg.setLineJoin(join)
  if join == "round" or join == "bevel" or join == "none" or join == "miter" then
    stack[sp].lineJoin = join
  else
    stack[sp].lineJoin = "miter"
  end
end

function vg.setLineDash(pattern)
  local st = stack[sp]
  if type(pattern) ~= "table" or #pattern == 0 then
    st.lineDash = nil
    return
  end
  local n = #pattern
  local out = {}
  local sum = 0
  for i = 1, n do
    local v = math_max(0, tonumber(pattern[i]) or 0)
    out[i] = v
    sum = sum + v
  end
  if sum <= 1e-5 then
    st.lineDash = nil
    return
  end
  -- Canvas2D spec: odd-length patterns are concatenated with themselves
  if n % 2 == 1 then
    for i = 1, n do
      out[n + i] = out[i]
    end
  end
  st.lineDash = out
end

function vg.setLineDashOffset(offset)
  stack[sp].lineDashOffset = tonumber(offset) or 0
end

function vg.setShadowBlur(blur)
  stack[sp].shadowBlur = math_max(0, tonumber(blur) or 0)
end

function vg.setShadowColor(r, g, b, a)
  local st = stack[sp]
  if type(r) == "table" then
    st.shadowR = r[1] or 1
    st.shadowG = r[2] or 1
    st.shadowB = r[3] or 1
    st.shadowA = (r[4] ~= nil) and r[4] or 1
    if type(g) == "number" then st.shadowA = st.shadowA * g end
  elseif type(r) == "string" then
    st.shadowR, st.shadowG, st.shadowB, st.shadowA = parseColorString(r)
    if type(g) == "number" then st.shadowA = st.shadowA * g end
  elseif type(r) == "number" then
    st.shadowR, st.shadowG, st.shadowB, st.shadowA = r, g or 1, b or 1, a ~= nil and a or 1
  else
    st.shadowR, st.shadowG, st.shadowB, st.shadowA = 0, 0, 0, 0
  end
end

function vg.setShadowOffset(ox, oy)
  local st = stack[sp]
  st.shadowOffsetX = tonumber(ox) or 0
  st.shadowOffsetY = tonumber(oy) or 0
end

function vg.setShadow(blur, color, ox, oy)
  vg.setShadowBlur(blur)
  if color ~= nil then
    vg.setShadowColor(color)
  end
  vg.setShadowOffset(ox or 0, oy or 0)
end

function vg.clearShadow()
  local st = stack[sp]
  st.shadowBlur = 0
  st.shadowA = 0
  st.shadowOffsetX = 0
  st.shadowOffsetY = 0
end

function vg.setBlendMode(mode)
  local norm = normalizeBlendMode(mode)
  stack[sp].blendMode = norm
  setVgBlendMode(norm)
end

local invRow0 = { 1, 0, 0 }
local invRow1 = { 0, 1, 0 }
local p0Vec = { 0, 0 }
local p1Vec = { 0, 0 }

local nextStopsId = 1

local function buildStops(rawStops)
  local n = math_min(8, #rawStops)
  local normStops = {}
  local normCols = {}
  for i = 1, 8 do
    local idx = math_min(i, n)
    local s = rawStops[idx]
    normStops[i] = s[1]
    local r, g, b, a = parseColorString(s[2])
    normCols[i] = { r, g, b, a }
  end
  local id = nextStopsId
  nextStopsId = nextStopsId + 1
  return n, normStops, normCols, id
end

function vg.compileStops(rawStops)
  local count, s, c, sid = buildStops(rawStops)
  return {
    stopCount = count,
    stops = s,
    colors = c,
    stopsId = sid
  }
end

function vg.linearGradientCompiled(x0, y0, x1, y1, compiled)
  return {
    type = 1,
    x0 = x0, y0 = y0,
    x1 = x1, y1 = y1,
    r0 = 0, r1 = 0,
    stopCount = compiled.stopCount,
    stops = compiled.stops,
    colors = compiled.colors,
    stopsId = compiled.stopsId
  }
end

function vg.radialGradientCompiled(x0, y0, r0, x1, y1, r1, compiled)
  return {
    type = 2,
    x0 = x0, y0 = y0,
    x1 = x1, y1 = y1,
    r0 = math_max(0, r0 or 0),
    r1 = math_max(0.001, r1 or 0.001),
    stopCount = compiled.stopCount,
    stops = compiled.stops,
    colors = compiled.colors,
    stopsId = compiled.stopsId
  }
end

function vg.linearGradient(x0, y0, x1, y1, rawStops)
  local count, s, c, sid = buildStops(rawStops)
  return {
    type = 1,
    x0 = x0, y0 = y0,
    x1 = x1, y1 = y1,
    r0 = 0, r1 = 0,
    stopCount = count,
    stops = s,
    colors = c,
    stopsId = sid
  }
end

function vg.radialGradient(x0, y0, r0, x1, y1, r1, rawStops)
  local count, s, c, sid = buildStops(rawStops)
  return {
    type = 2,
    x0 = x0, y0 = y0,
    x1 = x1, y1 = y1,
    r0 = math_max(0, r0 or 0),
    r1 = math_max(0.001, r1 or 0.001),
    stopCount = count,
    stops = s,
    colors = c,
    stopsId = sid
  }
end

function vg.setFillGradient(grad)
  stack[sp].fillGrad = grad
end

function vg.setStrokeGradient(grad)
  stack[sp].strokeGrad = grad
end

local lastBoundStopsId = -1

local function bindGradient(grad, st)
  local r0a, r0b, r0c, r1a, r1b, r1c = computeInverseMatrix(st)
  invRow0[1], invRow0[2], invRow0[3] = r0a, r0b, r0c
  invRow1[1], invRow1[2], invRow1[3] = r1a, r1b, r1c
  p0Vec[1], p0Vec[2] = grad.x0, grad.y0
  p1Vec[1], p1Vec[2] = grad.x1, grad.y1
  gradShader:send("u_invRow0", invRow0)
  gradShader:send("u_invRow1", invRow1)
  gradShader:send("u_gradType", grad.type)
  gradShader:send("u_p0", p0Vec)
  gradShader:send("u_p1", p1Vec)
  gradShader:send("u_r0", grad.r0)
  gradShader:send("u_r1", grad.r1)
  gradShader:send("u_alpha", st.alpha)

  if lastBoundStopsId ~= grad.stopsId then
    lastBoundStopsId = grad.stopsId or -2
    gradShader:send("u_stopCount", grad.stopCount)
    gradShader:send("u_stops", unpack(grad.stops, 1, 8))
    gradShader:send("u_colors", unpack(grad.colors, 1, 8))
  end

  love.graphics.setColor(1, 1, 1, 1)
  setVgShader(gradShader)
end

local function ensureSubPath()
  if not curPts then
    subCount = subCount + 1
    local spEntry = subPaths[subCount]
    if not spEntry then
      spEntry = { pts = {}, closed = false }
      subPaths[subCount] = spEntry
    else
      local p = spEntry.pts
      for i = #p, 1, -1 do p[i] = nil end
      spEntry.closed = false
    end
    curPts = spEntry.pts
    curClosed = false
  end
end

local function pushWorldPt(wx, wy)
  ensureSubPath()
  local n = #curPts
  if n >= 2 then
    local dx = wx - curPts[n - 1]
    local dy = wy - curPts[n]
    if dx * dx + dy * dy < 1e-6 then return end
  end
  curPts[n + 1] = wx
  curPts[n + 2] = wy
end

function vg.beginPath()
  subCount = 0
  curPts = nil
  curClosed = false
end

function vg.moveTo(x, y)
  curPts = nil
  ensureSubPath()
  local wx, wy = xform(x, y)
  curPts[1] = wx
  curPts[2] = wy
end

function vg.lineTo(x, y)
  local wx, wy = xform(x, y)
  pushWorldPt(wx, wy)
end

function vg.quadraticCurveTo(cx, cy, x, y, segments)
  ensureSubPath()
  local n = #curPts
  local x0, y0
  if n >= 2 then
    x0, y0 = curPts[n - 1], curPts[n]
  else
    x0, y0 = xform(cx, cy)
    pushWorldPt(x0, y0)
  end
  local wcx, wcy = xform(cx, cy)
  local wx, wy = xform(x, y)
  local segs = segments
  if not segs then
    local span = math_abs(wx - x0) + math_abs(wy - y0)
    segs = math_max(6, math_min(14, math_floor(span * 0.18 + 6)))
  end
  for i = 1, segs do
    local t = i / segs
    local it = 1 - t
    local px = it * it * x0 + 2 * it * t * wcx + t * t * wx
    local py = it * it * y0 + 2 * it * t * wcy + t * t * wy
    pushWorldPt(px, py)
  end
end

function vg.bezierCurveTo(c1x, c1y, c2x, c2y, x, y, segments)
  ensureSubPath()
  local n = #curPts
  local x0, y0
  if n >= 2 then
    x0, y0 = curPts[n - 1], curPts[n]
  else
    x0, y0 = xform(c1x, c1y)
    pushWorldPt(x0, y0)
  end
  local wc1x, wc1y = xform(c1x, c1y)
  local wc2x, wc2y = xform(c2x, c2y)
  local wx, wy = xform(x, y)
  local segs = segments
  if not segs then
    local span = math_abs(wx - x0) + math_abs(wy - y0)
    segs = math_max(7, math_min(16, math_floor(span * 0.22 + 7)))
  end
  for i = 1, segs do
    local t = i / segs
    local it = 1 - t
    local it2 = it * it
    local t2 = t * t
    local b0 = it2 * it
    local b1 = 3 * it2 * t
    local b2 = 3 * it * t2
    local b3 = t2 * t
    local px = b0 * x0 + b1 * wc1x + b2 * wc2x + b3 * wx
    local py = b0 * y0 + b1 * wc1y + b2 * wc2y + b3 * wy
    pushWorldPt(px, py)
  end
end

function vg.arc(cx, cy, r, a0, a1, ccw, segments)
  local sweep = a1 - a0
  if ccw then
    if sweep > 0 then sweep = sweep - TAU end
  else
    if sweep < 0 then sweep = sweep + TAU end
  end
  if math_abs(sweep) < 1e-6 and math_abs(a1 - a0) >= TAU - 1e-4 then
    sweep = ccw and -TAU or TAU
  end
  local segs = segments or math_max(8, math_floor(math_abs(sweep) * r * 0.35 + 7))
  segs = math_min(48, math_max(8, segs))
  for i = 0, segs do
    local ang = a0 + sweep * (i / segs)
    local wx, wy = xform(cx + math_cos(ang) * r, cy + math_sin(ang) * r)
    pushWorldPt(wx, wy)
  end
end

function vg.ellipse(cx, cy, rx, ry, rot, a0, a1, ccw, segments)
  rot = rot or 0
  a0 = a0 or 0
  a1 = a1 or TAU
  local sweep = a1 - a0
  if ccw then
    if sweep > 0 then sweep = sweep - TAU end
  else
    if sweep < 0 then sweep = sweep + TAU end
  end
  if math_abs(sweep) < 1e-6 and math_abs(a1 - a0) >= TAU - 1e-4 then
    sweep = ccw and -TAU or TAU
  end
  local cr = math_cos(rot)
  local sr = math_sin(rot)
  local maxR = math_max(rx, ry)
  local segs = segments or math_max(16, math_min(72, math_floor(math_abs(sweep) * maxR * 0.45 + 18)))
  for i = 0, segs do
    local ang = a0 + sweep * (i / segs)
    local lx = math_cos(ang) * rx
    local ly = math_sin(ang) * ry
    local wx, wy = xform(cx + lx * cr - ly * sr, cy + lx * sr + ly * cr)
    pushWorldPt(wx, wy)
  end
end

function vg.rect(x, y, w, h)
  vg.moveTo(x, y)
  vg.lineTo(x + w, y)
  vg.lineTo(x + w, y + h)
  vg.lineTo(x, y + h)
  vg.closePath()
end

function vg.roundRectPath(x, y, w, h, r)
  local maxR = math_min(math_abs(w) * 0.5, math_abs(h) * 0.5)
  local tl, tr, br, bl
  if type(r) == "table" then
    tl = math_min(math_max(0, r[1] or 0), maxR)
    tr = math_min(math_max(0, r[2] or 0), maxR)
    br = math_min(math_max(0, r[3] or 0), maxR)
    bl = math_min(math_max(0, r[4] or 0), maxR)
  else
    local sr = math_min(math_max(0, r or 0), maxR)
    tl, tr, br, bl = sr, sr, sr, sr
  end
  if tl <= 0.05 and tr <= 0.05 and br <= 0.05 and bl <= 0.05 then
    vg.rect(x, y, w, h)
    return
  end
  vg.moveTo(x + tl, y)
  vg.lineTo(x + w - tr, y)
  if tr > 0.05 then vg.arc(x + w - tr, y + tr, tr, -math_pi * 0.5, 0) end
  vg.lineTo(x + w, y + h - br)
  if br > 0.05 then vg.arc(x + w - br, y + h - br, br, 0, math_pi * 0.5) end
  vg.lineTo(x + bl, y + h)
  if bl > 0.05 then vg.arc(x + bl, y + h - bl, bl, math_pi * 0.5, math_pi) end
  vg.lineTo(x, y + tl)
  if tl > 0.05 then vg.arc(x + tl, y + tl, tl, math_pi, math_pi * 1.5) end
  vg.closePath()
end

function vg.closePath()
  if subCount > 0 then
    subPaths[subCount].closed = true
    curClosed = true
  end
end

local function cleanPolygonPts(srcPts)
  local n = #srcPts
  if n < 6 then return nil, 0 end
  local k = 0
  for i = 1, n, 2 do
    local x, y = srcPts[i], srcPts[i + 1]
    if k == 0 then
      k = 2
      workPts[1], workPts[2] = x, y
    else
      local dx = x - workPts[k - 1]
      local dy = y - workPts[k]
      if dx * dx + dy * dy >= 1e-6 then
        k = k + 2
        workPts[k - 1] = x
        workPts[k] = y
      end
    end
  end
  -- Remove closing duplicate if identical to start
  if k >= 6 then
    local dx = workPts[k - 1] - workPts[1]
    local dy = workPts[k] - workPts[2]
    if dx * dx + dy * dy < 1e-6 then
      k = k - 2
    end
  end
  if k < 6 then return nil, 0 end
  for i = #cleanScratch, k + 1, -1 do cleanScratch[i] = nil end
  for i = 1, k do cleanScratch[i] = workPts[i] end
  return cleanScratch, k
end

local function isConvexPoly(pts, k)
  if k == 6 then return true end
  local sign = 0
  local nVerts = k * 0.5
  for i = 0, nVerts - 1 do
    local i0 = i * 2 + 1
    local i1 = ((i + 1) % nVerts) * 2 + 1
    local i2 = ((i + 2) % nVerts) * 2 + 1
    local dx1 = pts[i1] - pts[i0]
    local dy1 = pts[i1 + 1] - pts[i0 + 1]
    local dx2 = pts[i2] - pts[i1]
    local dy2 = pts[i2 + 1] - pts[i1 + 1]
    local cross = dx1 * dy2 - dy1 * dx2
    if math_abs(cross) > 1e-5 then
      if sign == 0 then
        sign = cross > 0 and 1 or -1
      elseif (cross > 0 and 1 or -1) ~= sign then
        return false
      end
    end
  end
  return true
end

local function drawFilledPoly(pts)
  local clean, k = cleanPolygonPts(pts)
  if not clean or k < 6 then return end
  if isConvexPoly(clean, k) then
    love.graphics.polygon("fill", clean)
    return
  end
  local ok, tris = pcall(love.math.triangulate, clean)
  if ok and tris then
    for i = 1, #tris do
      love.graphics.polygon("fill", tris[i])
    end
  else
    pcall(love.graphics.polygon, "fill", clean)
  end
end

local function drawFilledPolyExpanded(pts, expandR, ox, oy)
  local clean, k = cleanPolygonPts(pts)
  if not clean or k < 6 then return end
  local cx, cy = 0, 0
  local nVerts = k * 0.5
  for i = 1, k, 2 do
    cx = cx + clean[i]
    cy = cy + clean[i + 1]
  end
  cx = cx / nVerts
  cy = cy / nVerts
  for i = #shadowPts, k + 1, -1 do shadowPts[i] = nil end
  for i = 1, k, 2 do
    local vx = clean[i] - cx
    local vy = clean[i + 1] - cy
    local d = math_sqrt(vx * vx + vy * vy)
    if d > 1e-4 then
      local s = (d + expandR) / d
      shadowPts[i] = cx + vx * s + ox
      shadowPts[i + 1] = cy + vy * s + oy
    else
      shadowPts[i] = clean[i] + ox
      shadowPts[i + 1] = clean[i + 1] + oy
    end
  end
  if isConvexPoly(shadowPts, k) then
    love.graphics.polygon("fill", shadowPts)
    return
  end
  local ok, tris = pcall(love.math.triangulate, shadowPts)
  if ok and tris then
    for i = 1, #tris do
      love.graphics.polygon("fill", tris[i])
    end
  else
    pcall(love.graphics.polygon, "fill", shadowPts)
  end
end

local function applyFillState(st)
  setVgBlendMode(st.blendMode)
  if inStencilPass then
    stencilDrew = true
    setVgShader(nil)
    love.graphics.setColor(1, 1, 1, 1)
  elseif st.fillGrad and gradShader then
    bindGradient(st.fillGrad, st)
  else
    setVgShader(nil)
    setLoveColorForBlend(st.fr, st.fg, st.fb, st.fa * st.alpha, st.blendMode)
  end
end

local FILL_SHADOW_PASSES = {
  { scale = 1.15, alpha = 0.07 },
  { scale = 0.65, alpha = 0.15 },
  { scale = 0.30, alpha = 0.26 },
}

local STROKE_SHADOW_PASSES = {
  { add = 1.40, alpha = 0.14 },
  { add = 0.85, alpha = 0.24 },
  { add = 0.40, alpha = 0.38 },
}

function vg.fill()
  if subCount == 0 then return end
  local st = stack[sp]
  setVgBlendMode(st.blendMode)

  if not inStencilPass and st.shadowBlur > 0.1 and st.shadowA > 0.001 then
    setVgShader(nil)
    local scaleAvg = math_sqrt(math_abs(st.a * st.d - st.b * st.c))
    local blurPx = st.shadowBlur * scaleAvg
    local ox = st.shadowOffsetX * st.a + st.shadowOffsetY * st.c
    local oy = st.shadowOffsetX * st.b + st.shadowOffsetY * st.d
    for p = 1, 3 do
      local pass = FILL_SHADOW_PASSES[p]
      setLoveColorForBlend(st.shadowR, st.shadowG, st.shadowB, st.shadowA * st.alpha * pass.alpha, st.blendMode)
      for i = 1, subCount do
        drawFilledPolyExpanded(subPaths[i].pts, blurPx * pass.scale, ox, oy)
      end
    end
  end

  applyFillState(st)

  for i = 1, subCount do
    drawFilledPoly(subPaths[i].pts)
  end

  if not inStencilPass and st.fillGrad then
    setVgShader(nil)
  end
end

-- Helper: draws an external half-disk cap (radius r) at endpoint (px, py) facing outward direction (dx, dy).
local function drawRoundCap(px, py, dx, dy, r)
  local segs = 6
  local baseAng = math_atan2(dy, dx) - math_pi * 0.5
  capPts[1] = px
  capPts[2] = py
  for i = 0, segs do
    local ang = baseAng + (i / segs) * math_pi
    capPts[(i + 1) * 2 + 1] = px + math_cos(ang) * r
    capPts[(i + 1) * 2 + 2] = py + math_sin(ang) * r
  end
  for i = #capPts, (segs + 2) * 2 + 1, -1 do capPts[i] = nil end
  love.graphics.polygon("fill", capPts)
end

-- Helper: draws a rounded exterior join sector at vertex (vx, vy) between incoming dir (inDx, inDy) and outgoing dir (outDx, outDy).
local function drawRoundJoin(vx, vy, inDx, inDy, outDx, outDy, r)
  local cross = inDx * outDy - inDy * outDx
  if math_abs(cross) < 1e-4 then return end
  -- Exterior normal points opposite to the turn side
  local sign = cross > 0 and -1 or 1
  local n1x, n1y = -inDy * sign, inDx * sign
  local n2x, n2y = -outDy * sign, outDx * sign
  local a1 = math_atan2(n1y, n1x)
  local a2 = math_atan2(n2y, n2x)
  local diff = a2 - a1
  if sign < 0 then
    while diff < 0 do diff = diff + TAU end
    while diff > TAU do diff = diff - TAU end
  else
    while diff > 0 do diff = diff - TAU end
    while diff < -TAU do diff = diff + TAU end
  end
  if math_abs(diff) < 0.05 or math_abs(diff) > math_pi + 0.01 then return end
  local segs = 5
  joinPts[1] = vx
  joinPts[2] = vy
  for i = 0, segs do
    local ang = a1 + diff * (i / segs)
    joinPts[(i + 1) * 2 + 1] = vx + math_cos(ang) * r
    joinPts[(i + 1) * 2 + 2] = vy + math_sin(ang) * r
  end
  for i = #joinPts, (segs + 2) * 2 + 1, -1 do joinPts[i] = nil end
  love.graphics.polygon("fill", joinPts)
end

local function strokePolyWithCapsAndJoins(pts, np, closed, effW, lineCap, lineJoin, allowDecorations)
  if np < 4 then return end
  local outPts = pts
  local outN = np

  if not closed and lineCap == "square" and allowDecorations then
    local halfW = effW * 0.5
    for j = #dashSegmentScratch, np + 1, -1 do dashSegmentScratch[j] = nil end
    for j = 1, np do dashSegmentScratch[j] = pts[j] end
    local dx0 = pts[3] - pts[1]
    local dy0 = pts[4] - pts[2]
    local l0 = math_sqrt(dx0 * dx0 + dy0 * dy0)
    if l0 > 1e-4 then
      dashSegmentScratch[1] = pts[1] - (dx0 / l0) * halfW
      dashSegmentScratch[2] = pts[2] - (dy0 / l0) * halfW
    end
    local dx1 = pts[np - 1] - pts[np - 3]
    local dy1 = pts[np] - pts[np - 2]
    local l1 = math_sqrt(dx1 * dx1 + dy1 * dy1)
    if l1 > 1e-4 then
      dashSegmentScratch[np - 1] = pts[np - 1] + (dx1 / l1) * halfW
      dashSegmentScratch[np] = pts[np] + (dy1 / l1) * halfW
    end
    outPts = dashSegmentScratch
  end

  if closed then
    for j = #closedPtsScratch, outN + 3, -1 do closedPtsScratch[j] = nil end
    for j = 1, outN do closedPtsScratch[j] = outPts[j] end
    closedPtsScratch[outN + 1] = outPts[1]
    closedPtsScratch[outN + 2] = outPts[2]
    love.graphics.line(closedPtsScratch)
  else
    love.graphics.line(outPts)
  end

  if not allowDecorations or effW < 1.2 then return end
  local r = effW * 0.5

  if not closed and lineCap == "round" then
    local dx0, dy0 = outPts[1] - outPts[3], outPts[2] - outPts[4]
    local l0 = math_sqrt(dx0 * dx0 + dy0 * dy0)
    if l0 > 1e-4 then
      drawRoundCap(outPts[1], outPts[2], dx0 / l0, dy0 / l0, r)
    end
    local dx1, dy1 = outPts[outN - 1] - outPts[outN - 3], outPts[outN] - outPts[outN - 2]
    local l1 = math_sqrt(dx1 * dx1 + dy1 * dy1)
    if l1 > 1e-4 then
      drawRoundCap(outPts[outN - 1], outPts[outN], dx1 / l1, dy1 / l1, r)
    end
  end

  if lineJoin == "round" and outN >= 6 then
    local nVerts = outN * 0.5
    local startIdx = closed and 0 or 1
    local endIdx = closed and (nVerts - 1) or (nVerts - 2)
    for vi = startIdx, endIdx do
      local pIdx = ((vi - 1) % nVerts) * 2 + 1
      local cIdx = vi * 2 + 1
      local nIdx = ((vi + 1) % nVerts) * 2 + 1
      local inDx = outPts[cIdx] - outPts[pIdx]
      local inDy = outPts[cIdx + 1] - outPts[pIdx + 1]
      local inLen = math_sqrt(inDx * inDx + inDy * inDy)
      local outDx = outPts[nIdx] - outPts[cIdx]
      local outDy = outPts[nIdx + 1] - outPts[cIdx + 1]
      local outLen = math_sqrt(outDx * outDx + outDy * outDy)
      if inLen > 1e-4 and outLen > 1e-4 then
        drawRoundJoin(outPts[cIdx], outPts[cIdx + 1], inDx / inLen, inDy / inLen, outDx / outLen, outDy / outLen, r)
      end
    end
  end
end

local function strokeDashedSubpath(pts, np, closed, dashPat, dashOff, scaleAvg, effW, lineCap, lineJoin, allowDecorations)
  if np < 4 then return end
  local patN = #dashPat
  local totalPat = 0
  for i = 1, patN do
    totalPat = totalPat + dashPat[i] * scaleAvg
  end
  if totalPat <= 1e-4 then
    strokePolyWithCapsAndJoins(pts, np, closed, effW, lineCap, lineJoin, allowDecorations)
    return
  end

  -- Locate starting phase from dashOffset
  local off = ((dashOff * scaleAvg) % totalPat + totalPat) % totalPat
  local patIdx = 1
  local patRem = dashPat[1] * scaleAvg
  while off > 0 and patRem <= off + 1e-6 do
    off = off - patRem
    patIdx = (patIdx % patN) + 1
    patRem = dashPat[patIdx] * scaleAvg
  end
  patRem = patRem - off
  local isDraw = (patIdx % 2 == 1)

  local segCount = closed and (np * 0.5) or (np * 0.5 - 1)
  local nVerts = np * 0.5
  local curDashLen = 0

  local function flushDash()
    if curDashLen >= 4 then
      for j = #dashPts, curDashLen + 1, -1 do dashPts[j] = nil end
      strokePolyWithCapsAndJoins(dashPts, curDashLen, false, effW, lineCap, lineJoin, allowDecorations)
    end
    curDashLen = 0
  end

  for si = 0, segCount - 1 do
    local i0 = si * 2 + 1
    local i1 = ((si + 1) % nVerts) * 2 + 1
    local x0, y0 = pts[i0], pts[i0 + 1]
    local x1, y1 = pts[i1], pts[i1 + 1]
    local dx, dy = x1 - x0, y1 - y0
    local segLen = math_sqrt(dx * dx + dy * dy)
    if segLen > 1e-5 then
      local ux, uy = dx / segLen, dy / segLen
      local pos = 0
      while pos < segLen - 1e-5 do
        local step = math_min(segLen - pos, patRem)
        local sx = x0 + ux * pos
        local sy = y0 + uy * pos
        local ex = x0 + ux * (pos + step)
        local ey = y0 + uy * (pos + step)
        if isDraw then
          if curDashLen == 0 then
            dashPts[1] = sx
            dashPts[2] = sy
            curDashLen = 2
          end
          dashPts[curDashLen + 1] = ex
          dashPts[curDashLen + 2] = ey
          curDashLen = curDashLen + 2
        end
        pos = pos + step
        patRem = patRem - step
        if patRem <= 1e-5 then
          if isDraw then
            flushDash()
          end
          patIdx = (patIdx % patN) + 1
          patRem = dashPat[patIdx] * scaleAvg
          isDraw = (patIdx % 2 == 1)
        end
      end
    end
  end
  if isDraw and curDashLen >= 4 then
    flushDash()
  end
end

local function renderStrokeSubpaths(st, effW, scaleAvg, allowDecorations)
  local joinMode = (st.lineJoin == "round") and "bevel" or (st.lineJoin or "miter")
  setVgLineWidth(effW)
  setVgLineJoin(joinMode)

  for i = 1, subCount do
    local spEntry = subPaths[i]
    local pts = spEntry.pts
    local np = #pts
    if np >= 4 then
      if st.lineDash and not inStencilPass then
        strokeDashedSubpath(pts, np, spEntry.closed, st.lineDash, st.lineDashOffset, scaleAvg, effW, st.lineCap, st.lineJoin, allowDecorations)
      else
        strokePolyWithCapsAndJoins(pts, np, spEntry.closed, effW, st.lineCap, st.lineJoin, allowDecorations)
      end
    end
  end
end

function vg.stroke()
  if subCount == 0 then return end
  local st = stack[sp]
  setVgBlendMode(st.blendMode)
  local scaleAvg = math_sqrt(math_abs(st.a * st.d - st.b * st.c))
  local effW = math_max(0.2, st.lineWidth * scaleAvg)

  -- Glow / shadowBlur passes behind primary stroke
  if not inStencilPass and st.shadowBlur > 0.1 and st.shadowA > 0.001 then
    setVgShader(nil)
    local blurPx = st.shadowBlur * scaleAvg
    local ox = st.shadowOffsetX * st.a + st.shadowOffsetY * st.c
    local oy = st.shadowOffsetX * st.b + st.shadowOffsetY * st.d
    local hasOffset = (math_abs(ox) > 1e-3 or math_abs(oy) > 1e-3)
    if hasOffset then
      love.graphics.push()
      love.graphics.translate(ox, oy)
    end
    for p = 1, 3 do
      local pass = STROKE_SHADOW_PASSES[p]
      setLoveColorForBlend(st.shadowR, st.shadowG, st.shadowB, st.shadowA * st.alpha * pass.alpha, st.blendMode)
      renderStrokeSubpaths(st, effW + blurPx * pass.add, scaleAvg, false)
    end
    if hasOffset then
      love.graphics.pop()
    end
  end

  if inStencilPass then
    setVgShader(nil)
    love.graphics.setColor(1, 1, 1, 1)
  elseif st.strokeGrad and gradShader then
    bindGradient(st.strokeGrad, st)
  else
    setVgShader(nil)
    setLoveColorForBlend(st.sr, st.sg, st.sb, st.sa * st.alpha, st.blendMode)
  end

  renderStrokeSubpaths(st, effW, scaleAvg, not inStencilPass)

  if not inStencilPass and st.strokeGrad then
    setVgShader(nil)
  end
end

local MAX_CLIP_DEPTH = 8
local clipState = {}
local clipMaskRunners = {}

local function initClipSlot(d)
  local cs = { a = 1, b = 0, c = 0, d = 1, tx = 0, ty = 0, fn = nil }
  clipState[d] = cs
  clipMaskRunners[d] = function()
    local prevIn = inStencilPass
    local prevDrew = stencilDrew
    inStencilPass = true
    stencilDrew = false
    setVgShader(nil)
    vg.push()
    local curSt = stack[sp]
    curSt.a, curSt.b, curSt.c, curSt.d, curSt.tx, curSt.ty = cs.a, cs.b, cs.c, cs.d, cs.tx, cs.ty
    curSt.blendMode = "alpha"
    curSt.shadowBlur = 0
    curSt.shadowA = 0
    subCount = 0
    curPts = nil
    local okMask, errMask = pcall(cs.fn)
    if okMask and (not stencilDrew) and subCount > 0 then
      vg.fill()
    end
    vg.pop()
    inStencilPass = prevIn
    stencilDrew = prevDrew
    if not okMask then error(errMask) end
  end
  return cs
end

for d = 1, MAX_CLIP_DEPTH do
  initClipSlot(d)
end

function vg.clip(clipFn, contentFn)
  local prevDepth = stencilDepth
  local nextDepth = prevDepth + 1
  stencilDepth = nextDepth

  local cs = clipState[nextDepth]
  if not cs then
    cs = initClipSlot(nextDepth)
  end
  local st = stack[sp]
  cs.a, cs.b, cs.c, cs.d, cs.tx, cs.ty = st.a, st.b, st.c, st.d, st.tx, st.ty
  cs.fn = clipFn
  local drawMask = clipMaskRunners[nextDepth]

  if prevDepth == 0 then
    love.graphics.stencil(drawMask, "replace", 1, false)
    love.graphics.setStencilTest("gequal", 1)
    vg.push()
    local ok, err = pcall(contentFn)
    vg.pop()
    love.graphics.setStencilTest()
    stencilDepth = 0
    cs.fn = nil
    if not ok then error(err) end
  else
    love.graphics.stencil(drawMask, "increment", 1, true)
    love.graphics.setStencilTest("gequal", stencilDepth)
    vg.push()
    local ok, err = pcall(contentFn)
    vg.pop()
    love.graphics.stencil(drawMask, "decrement", 1, true)
    love.graphics.setStencilTest("gequal", prevDepth)
    stencilDepth = prevDepth
    cs.fn = nil
    if not ok then error(err) end
  end
end

-- Direct primitive helpers (convex fast path skips triangulation)
function vg.fillRect(x, y, w, h)
  local st = stack[sp]
  setVgBlendMode(st.blendMode)

  if not inStencilPass and st.shadowBlur > 0.1 and st.shadowA > 0.001 then
    setVgShader(nil)
    local scaleAvg = math_sqrt(math_abs(st.a * st.d - st.b * st.c))
    local blurPx = st.shadowBlur * scaleAvg
    local ox = st.shadowOffsetX * st.a + st.shadowOffsetY * st.c
    local oy = st.shadowOffsetX * st.b + st.shadowOffsetY * st.d
    local x1, y1 = xform(x, y)
    local x2, y2 = xform(x + w, y)
    local x3, y3 = xform(x + w, y + h)
    local x4, y4 = xform(x, y + h)
    convexPts[1], convexPts[2] = x1, y1
    convexPts[3], convexPts[4] = x2, y2
    convexPts[5], convexPts[6] = x3, y3
    convexPts[7], convexPts[8] = x4, y4
    for i = #convexPts, 9, -1 do convexPts[i] = nil end
    for p = 1, 3 do
      local pass = FILL_SHADOW_PASSES[p]
      setLoveColorForBlend(st.shadowR, st.shadowG, st.shadowB, st.shadowA * st.alpha * pass.alpha, st.blendMode)
      drawFilledPolyExpanded(convexPts, blurPx * pass.scale, ox, oy)
    end
  end

  applyFillState(st)
  if st.b == 0 and st.c == 0 and not st.fillGrad and not inStencilPass then
    local rx = st.a * x + st.tx
    local ry = st.d * y + st.ty
    local rw = w * st.a
    local rh = h * st.d
    if rw < 0 then rx = rx + rw; rw = -rw end
    if rh < 0 then ry = ry + rh; rh = -rh end
    love.graphics.rectangle("fill", rx, ry, rw, rh)
    return
  end
  local x1, y1 = xform(x, y)
  local x2, y2 = xform(x + w, y)
  local x3, y3 = xform(x + w, y + h)
  local x4, y4 = xform(x, y + h)
  love.graphics.polygon("fill", x1, y1, x2, y2, x3, y3, x4, y4)
  if not inStencilPass and st.fillGrad then setVgShader(nil) end
end

function vg.strokeRect(x, y, w, h)
  vg.beginPath()
  vg.rect(x, y, w, h)
  vg.stroke()
end

function vg.roundRect(mode, x, y, w, h, r)
  vg.beginPath()
  vg.roundRectPath(x, y, w, h, r)
  if mode == "fill" then
    vg.fill()
  elseif mode == "line" or mode == "stroke" then
    vg.stroke()
  else
    vg.fill()
    vg.stroke()
  end
end

function vg.fillCircle(cx, cy, r, segs)
  if not r or r <= 0.05 then return end
  segs = segs or (r < 2.5 and 10 or (r < 8 and 16 or 24))
  local st = stack[sp]
  setVgBlendMode(st.blendMode)

  if not inStencilPass and st.shadowBlur > 0.1 and st.shadowA > 0.001 then
    setVgShader(nil)
    local ox = st.shadowOffsetX
    local oy = st.shadowOffsetY
    for p = 1, 3 do
      local pass = FILL_SHADOW_PASSES[p]
      local sr = r + st.shadowBlur * pass.scale
      for i = #shadowPts, segs * 2 + 1, -1 do shadowPts[i] = nil end
      for i = 0, segs - 1 do
        local ang = i * TAU / segs
        local wx, wy = xform(cx + ox + math_cos(ang) * sr, cy + oy + math_sin(ang) * sr)
        shadowPts[i * 2 + 1] = wx
        shadowPts[i * 2 + 2] = wy
      end
      setLoveColorForBlend(st.shadowR, st.shadowG, st.shadowB, st.shadowA * st.alpha * pass.alpha, st.blendMode)
      love.graphics.polygon("fill", shadowPts)
    end
  end

  for i = #convexPts, segs * 2 + 1, -1 do convexPts[i] = nil end
  for i = 0, segs - 1 do
    local ang = i * TAU / segs
    local wx, wy = xform(cx + math_cos(ang) * r, cy + math_sin(ang) * r)
    convexPts[i * 2 + 1] = wx
    convexPts[i * 2 + 2] = wy
  end
  applyFillState(st)
  love.graphics.polygon("fill", convexPts)
  if not inStencilPass and st.fillGrad then setVgShader(nil) end
end

function vg.strokeCircle(cx, cy, r, segs)
  if not r or r <= 0.05 then return end
  vg.beginPath()
  vg.arc(cx, cy, r, 0, TAU, false, segs or (r < 4 and 12 or 22))
  vg.closePath()
  vg.stroke()
end

function vg.fillEllipse(cx, cy, rx, ry, rot, segs)
  if not rx or not ry or rx <= 0.05 or ry <= 0.05 then return end
  rot = rot or 0
  segs = segs or (math_max(rx, ry) < 4 and 12 or 22)
  local cr = math_cos(rot)
  local sr = math_sin(rot)
  local st = stack[sp]
  setVgBlendMode(st.blendMode)

  if not inStencilPass and st.shadowBlur > 0.1 and st.shadowA > 0.001 then
    setVgShader(nil)
    local ox = st.shadowOffsetX
    local oy = st.shadowOffsetY
    for p = 1, 3 do
      local pass = FILL_SHADOW_PASSES[p]
      local erx = rx + st.shadowBlur * pass.scale
      local ery = ry + st.shadowBlur * pass.scale
      for i = #shadowPts, segs * 2 + 1, -1 do shadowPts[i] = nil end
      for i = 0, segs - 1 do
        local ang = i * TAU / segs
        local lx = math_cos(ang) * erx
        local ly = math_sin(ang) * ery
        local wx, wy = xform(cx + ox + lx * cr - ly * sr, cy + oy + lx * sr + ly * cr)
        shadowPts[i * 2 + 1] = wx
        shadowPts[i * 2 + 2] = wy
      end
      setLoveColorForBlend(st.shadowR, st.shadowG, st.shadowB, st.shadowA * st.alpha * pass.alpha, st.blendMode)
      love.graphics.polygon("fill", shadowPts)
    end
  end

  for i = #convexPts, segs * 2 + 1, -1 do convexPts[i] = nil end
  for i = 0, segs - 1 do
    local ang = i * TAU / segs
    local lx = math_cos(ang) * rx
    local ly = math_sin(ang) * ry
    local wx, wy = xform(cx + lx * cr - ly * sr, cy + lx * sr + ly * cr)
    convexPts[i * 2 + 1] = wx
    convexPts[i * 2 + 2] = wy
  end
  applyFillState(st)
  love.graphics.polygon("fill", convexPts)
  if not inStencilPass and st.fillGrad then setVgShader(nil) end
end

function vg.strokeEllipse(cx, cy, rx, ry, rot, segs)
  vg.beginPath()
  vg.ellipse(cx, cy, rx, ry, rot or 0, 0, TAU, false, segs or 36)
  vg.closePath()
  vg.stroke()
end

function vg.fillPolygon(points)
  if #points < 3 then return end
  vg.beginPath()
  vg.moveTo(points[1][1], points[1][2])
  for i = 2, #points do
    vg.lineTo(points[i][1], points[i][2])
  end
  vg.closePath()
  vg.fill()
end

function vg.strokePolygon(points)
  if #points < 2 then return end
  vg.beginPath()
  vg.moveTo(points[1][1], points[1][2])
  for i = 2, #points do
    vg.lineTo(points[i][1], points[i][2])
  end
  vg.closePath()
  vg.stroke()
end

function vg.polyline(points)
  if #points < 2 then return end
  vg.beginPath()
  vg.moveTo(points[1][1], points[1][2])
  for i = 2, #points do
    vg.lineTo(points[i][1], points[i][2])
  end
  vg.stroke()
end

function vg.dashedLine(x1, y1, x2, y2, dashLen, gapLen)
  dashLen = dashLen or 8
  gapLen = gapLen or 6
  local dx = x2 - x1
  local dy = y2 - y1
  local len = math_sqrt(dx * dx + dy * dy)
  if len < 1e-4 then return end
  local ux, uy = dx / len, dy / len
  local pos = 0
  vg.beginPath()
  while pos < len do
    local segEnd = math_min(len, pos + dashLen)
    vg.moveTo(x1 + ux * pos, y1 + uy * pos)
    vg.lineTo(x1 + ux * segEnd, y1 + uy * segEnd)
    pos = segEnd + gapLen
  end
  vg.stroke()
end

function vg.dashedArc(cx, cy, r, a0, a1, dashLen, gapLen)
  dashLen = dashLen or 8
  gapLen = gapLen or 6
  if r <= 0.1 then return end
  local stepAng = (dashLen + gapLen) / r
  local dashAng = dashLen / r
  local sweep = a1 - a0
  local dir = sweep >= 0 and 1 or -1
  local total = math_abs(sweep)
  local t = 0
  vg.beginPath()
  while t < total do
    local segEnd = math_min(total, t + dashAng)
    local sa = a0 + dir * t
    local ea = a0 + dir * segEnd
    local segs = math_max(2, math_floor(math_abs(ea - sa) * r * 0.35 + 2))
    vg.moveTo(cx + math_cos(sa) * r, cy + math_sin(sa) * r)
    for i = 1, segs do
      local ang = sa + (ea - sa) * (i / segs)
      vg.lineTo(cx + math_cos(ang) * r, cy + math_sin(ang) * r)
    end
    t = t + stepAng
  end
  vg.stroke()
end

function vg.dashedCircle(cx, cy, r, dashLen, gapLen, rotOffset)
  local off = rotOffset or 0
  vg.dashedArc(cx, cy, r, off, off + TAU, dashLen, gapLen)
end

function vg.dashedEllipse(cx, cy, rx, ry, rot, dashLen, gapLen)
  if rx <= 0.1 or ry <= 0.1 then return end
  dashLen = dashLen or 6
  gapLen = gapLen or 5
  rot = rot or 0
  local cr = math_cos(rot)
  local sr = math_sin(rot)
  local perim = math_pi * (3 * (rx + ry) - math_sqrt((3 * rx + ry) * (rx + 3 * ry)))
  local steps = math_max(24, math_min(144, math_floor(perim * 0.75)))
  local acc = 0
  local period = dashLen + gapLen
  local inDash = false
  local prevX, prevY = cx + rx * cr, cy + rx * sr

  vg.beginPath()
  for i = 1, steps do
    local ang = i * TAU / steps
    local lx = math_cos(ang) * rx
    local ly = math_sin(ang) * ry
    local px = cx + lx * cr - ly * sr
    local py = cy + lx * sr + ly * cr
    local segLen = math_sqrt((px - prevX) * (px - prevX) + (py - prevY) * (py - prevY))
    local phase = acc % period
    if phase < dashLen then
      if not inDash then
        vg.moveTo(prevX, prevY)
        inDash = true
      end
      vg.lineTo(px, py)
    else
      inDash = false
    end
    acc = acc + segLen
    prevX, prevY = px, py
  end
  vg.stroke()
end

return vg
