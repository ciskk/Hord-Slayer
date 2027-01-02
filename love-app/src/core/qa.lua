-- Automated QA CLI runner: warmup, FPS telemetry, assertions, PNG screenshot capture, JSON report.
local json = require("src.core.json")

local qa = {}

local scenario = nil
local outDir = nil
local qaCreatureOverride = nil
local qaFacingOverride = nil
local qualityOverride = nil
local skipUnits = false
local targetW = 1280
local targetH = 720
local active = false
local frameIdx = 0
local warmupFrames = 20
local totalFrames = 90
local captureRequested = false
local captureCompleted = false
local frameTimes = {}
local checkCallback = nil

qa.PARITY_SCENARIOS = {
  "v1_altar_roland_idle",
  "v1_altar_ignis_attack",
  "v1_altar_kael_power",
  "v1_altar_kragdor_idle",
  "v1_altar_valeria_attack",
  "v1_altar_locked_modal",
  "v1_altar_mobile",
  "v1_astrolabe_forge",
  "v1_astrolabe_blessings",
  "v1_bestiary_discovered",
  "v1_bestiary_locked",
  "v1_achievements_all",
  "v1_journey_monument",
  "v1_gameplay_horde_desktop",
  "v1_gameplay_desert_miniboss",
  "v1_gameplay_highlands_pickups",
  "v1_gameplay_blood_altar",
  "v1_gameplay_mobile",
  "v1_boss1_intro",
  "v1_boss1_combat",
  "v1_boss2_monolith",
  "v1_boss3_reaper",
  "v1_boss4_sovereign",
  "v1_boss4_death",
  "v1_modal_levelup_desktop",
  "v1_modal_levelup_mobile",
  "v1_modal_chest",
  "v1_modal_pause_desktop",
  "v1_modal_pause_mobile",
  "v1_hero_death_cinematic",
  "v1_modal_gameover",
  "v1_modal_victory",
}

local EXTRA_QA_SCENARIOS = {
  "v1_modal_gameover_zombie",
  "v1_modal_gameover_apophis",
  "v1_hero_death_disperse",
  "v1_hero_death_skeleton",
  "v1_dropped_chests_all_tiers",
  "v1_modal_chest_miniboss",
  "v1_modal_chest_altar",
  "v1_modal_chest_mobile",
  "v1_gameplay_kael_ult",
  "v1_skin_showcase",
  "v1_modal_pause_settings_desktop",
  "v1_home_settings_desktop",
  "v1_home_settings_mobile",
  "v1_altar_roland_attack",
  "v1_altar_roland_power",
  "v1_altar_roland_mobile",
  "v1_altar_kragdor_attack",
  "v1_altar_kragdor_draw",
  "v1_altar_kragdor_power",
  "v1_altar_kragdor_mobile",
  "v1_gameplay_kragdor_draw",
  "v1_boss2_monolith_slam",
  "v1_boss2_monolith_p3",
  "v1_boss2_monolith_idle",
  "v1_boss2_monolith_clap",
  "v1_boss2_monolith_cataclysm",
  "v1_boss2_monolith_pillars",
  "v1_boss2_monolith_stagger",
  "v1_boss2_monolith_slags",
  "v1_boss2_intro_hands",
  "v1_boss2_intro_hoist",
  "v1_boss2_intro_roar",
  "v1_boss2_intro_scar",
  "v1_boss2_death_act1",
  "v1_boss2_death_act1_crack",
  "v1_boss2_death_act2",
  "v1_boss2_death_act3",
  "v1_boss2_death_act3_pulse",
  "v1_boss2_death_act4_burial",
  "v1_boss2_death_act4_mist",
  "v1_boss2_death_act4",
  "v1_boss2_death_relic",
  "v1_boss2_death_matrix",
  "v1_boss1_intro_seal",
  "v1_boss1_intro_transition",
  "v1_boss1_intro_emerge",
  "v1_boss1_intro_wings",
  "v1_boss1_intro_roar",
  "v1_boss1_intro_skip",
  "v1_boss1_intro_end",
  "v1_boss1_death_agony",
  "v1_boss1_death_cloud",
  "v1_boss1_death_scatter",
  "v1_boss1_death_fade",
  "boss1_mist_dash_qa",
  "v1_boss1_mist_combat",
  "v1_boss3_intro",
  "v1_boss3_intro_act1",
  "v1_boss3_intro_act2",
  "v1_boss3_intro_act3",
  "v1_boss3_intro_act4",
  "v1_boss3_intro_act5",
  "v1_boss3_reaper_p1",
  "v1_boss3_reaper_p2",
  "v1_boss3_reaper_vuln",
  "v1_boss3_walk_p1_contact",
  "v1_boss3_walk_p1_passing",
  "v1_boss3_walk_p2_stride",
  "v1_boss3_walk_p3_dual",
  "v1_boss3_attack_cleave1",
  "v1_boss3_attack_cleave2_p3",
  "v1_boss3_attack_vortex",
  "v1_boss3_attack_death_toll",
  "v1_boss3_attack_triad",
  "v1_boss3_attack_boomerang",
  "v1_boss3_p3_throne_reassemble",
  "v1_boss3_p3_throne_seated",
  "v1_boss3_p3_throne_sweep",
  "v1_boss3_p3_throne_orbit",
  "v1_boss3_death_act1",
  "v1_boss3_death_act2",
  "v1_boss3_death_act3",
  "v1_boss3_death_act4",
  "v1_bestiary_thanatos",
  "v1_boss4_intro",
  "v1_arena_ashlands",
  "v1_arena_sandworm",
  "v1_boss5_apophis",
  "v1_boss5_apophis_p2",
  "v1_boss5_apophis_quicksand",
  "v1_boss5_apophis_cataclysm",
  "v1_boss5_apophis_death_agony",
  "v1_boss5_apophis_death",
  "v1_boss5_apophis_death_storm",
  "v1_boss5_apophis_death_reveal",
  "v1_boss5_apophis_banner",
  "v1_boss5_apophis_cinematic",
  "v1_boss5_apophis_submerged",
  "v1_boss5_apophis_exposed",
  "v1_bestiary_apophis",
  "v1_achievements_apophis",
  "v1_achievements_all_bosses",
  "boss5_intro_approach_qa",
  "boss5_intro_trail_closeup_qa",
  "boss5_intro_breach_qa",
  "boss5_live_anim_qa",
  "boss5_live_states_qa",
  "boss5_tail_whip_qa",
  "boss5_eggs_qa",
  "boss5_outcrops_qa",
  "boss5_ring_qa",
  "boss5_coil_dash_qa",
  "boss5_leap_f1_qa",
  "boss5_flip_fade_qa",
  "boss2_pillars_qa",
  "v1_altar_ignis_power",
  "v1_gameplay_ignis_ult_active",
  "v1_gameplay_ignis_ult_scorch_hot",
  "v1_gameplay_ignis_ult_scorch_cool",
  "v1_gameplay_ignis_ult_strafe_active",
}

local PARITY_SET = {}
for _, name in ipairs(qa.PARITY_SCENARIOS) do
  PARITY_SET[name] = true
end
for _, name in ipairs(EXTRA_QA_SCENARIOS) do
  PARITY_SET[name] = true
end

function qa.isParityScenario(name)
  return name ~= nil and PARITY_SET[name] == true
end

local function parseArgs(args)
  if type(args) ~= "table" then return end
  for _, v in ipairs(args) do
    if type(v) == "string" then
      local s = v:match("^%-%-qa=(.+)$")
      if s then scenario = s end
      local c = v:match("^%-%-qa%-creature=(.+)$")
      if c then qaCreatureOverride = c end
      local fa = v:match("^%-%-qa%-facing=(-?1)$")
      if fa then qaFacingOverride = tonumber(fa) end
      local q = v:match("^%-%-quality=(.+)$")
      if q == "low" or q == "medium" or q == "high" then qualityOverride = q end
      local o = v:match("^%-%-out=(.+)$")
      if o then outDir = o end
      local rw, rh = v:match("^%-%-res=(%d+)x(%d+)$")
      if rw and rh then
        targetW = tonumber(rw)
        targetH = tonumber(rh)
      end
      local fr = v:match("^%-%-frames=(%d+)$")
      if fr then
        local n = math.max(35, tonumber(fr) or 90)
        totalFrames = n
      end
      if v == "--skip-units" then skipUnits = true end
    end
  end
end

function qa.init(args)
  skipUnits = false
  parseArgs(args)
  active = scenario ~= nil
  frameIdx = 0
  captureRequested = false
  captureCompleted = false
  frameTimes = {}
end

function qa.isActive()
  return active
end

function qa.getScenario()
  return scenario
end

function qa.getQualityOverride()
  return qualityOverride
end

function qa.shouldSkipUnits()
  return skipUnits
end

function qa.registerChecks(fn)
  checkCallback = fn
end

function qa.update(dtSec)
  if not active or captureCompleted then return end
  frameIdx = frameIdx + 1
  if frameIdx > warmupFrames and dtSec > 0 then
    frameTimes[#frameTimes + 1] = dtSec
  end
end

local function computeMetrics()
  local n = #frameTimes
  if n == 0 then
    return { fps_avg = 0, fps_1pct_low = 0, frame_ms_p95 = 0, samples = 0 }
  end
  local sorted = {}
  local sum = 0
  for i = 1, n do
    sorted[i] = frameTimes[i]
    sum = sum + frameTimes[i]
  end
  table.sort(sorted)
  local avgDt = sum / n
  local fpsAvg = avgDt > 0 and (1 / avgDt) or 0
  local p95Idx = math.max(1, math.min(n, math.ceil(n * 0.95)))
  local p99Idx = math.max(1, math.min(n, math.ceil(n * 0.99)))
  local p95Ms = sorted[p95Idx] * 1000
  local p99Dt = sorted[p99Idx]
  local fps1PctLow = p99Dt > 0 and (1 / p99Dt) or 0
  return {
    fps_avg = math.floor(fpsAvg * 10 + 0.5) / 10,
    fps_1pct_low = math.floor(fps1PctLow * 10 + 0.5) / 10,
    frame_ms_p95 = math.floor(p95Ms * 100 + 0.5) / 100,
    samples = n
  }
end

local function ensureDir(dir)
  if not dir or dir == "" then return end
  local winDir = dir:gsub("/", "\\")
  os.execute('if not exist "' .. winDir .. '" mkdir "' .. winDir .. '"')
end

function qa.afterDraw()
  if not active or captureRequested or captureCompleted then return end
  if frameIdx < totalFrames then return end

  captureRequested = true
  local w, h = love.graphics.getDimensions()
  local metrics = computeMetrics()
  local checkRes = checkCallback and checkCallback(metrics) or { passed = true, checks = {} }
  local passed = checkRes.passed == true and (metrics.fps_avg >= 120)

  local dir = (outDir and outDir ~= "") and outDir or "qa_captures"
  ensureDir(dir)

  local baseName = qualityOverride
    and string.format("%s_%s_%dx%d", scenario, qualityOverride, targetW, targetH)
    or string.format("%s_%dx%d", scenario, targetW, targetH)
  local pngPath = dir .. "/" .. baseName .. ".png"
  local reportPath = dir .. "/" .. baseName .. "_report.json"

  local report = {
    scenario = scenario,
    visual_quality = qualityOverride,
    width = w,
    height = h,
    passed = passed,
    fps_avg = metrics.fps_avg,
    fps_1pct_low = metrics.fps_1pct_low,
    frame_ms_p95 = metrics.frame_ms_p95,
    samples = metrics.samples,
    lua_mem_kb = math.floor(collectgarbage("count")),
    checks = checkRes.checks or {}
  }

  love.graphics.captureScreenshot(function(imgData)
    local encoded = imgData:encode("png"):getString()
    local fPng, errPng = io.open(pngPath, "wb")
    if not fPng then
      io.stderr:write("Failed to write PNG: " .. tostring(errPng) .. "\n")
      love.event.quit(1)
      return
    end
    fPng:write(encoded)
    fPng:close()

    local fJson, errJson = io.open(reportPath, "wb")
    if not fJson then
      io.stderr:write("Failed to write report: " .. tostring(errJson) .. "\n")
      love.event.quit(1)
      return
    end
    fJson:write(json.encode(report, true))
    fJson:close()

    print(string.format("[QA] %s (%dx%d) passed=%s fps_avg=%.1f 1pct_low=%.1f p95=%.2fms",
      scenario, w, h, tostring(passed), metrics.fps_avg, metrics.fps_1pct_low, metrics.frame_ms_p95))
    io.flush()
    captureCompleted = true
    love.event.quit(passed and 0 or 1)
  end)
end

local function copyHandState(dst, src)
  dst.x = src.x
  dst.y = src.y
  dst.lift = src.lift
  dst.rot = src.rot
  dst.grip = src.grip
  dst.heat = src.heat
  dst.pose = src.pose
  dst.spread = src.spread
  dst.curl = src.curl
  dst.palmScale = src.palmScale
  dst.wristLagX = src.wristLagX
  dst.wristLagY = src.wristLagY
  dst.prevX = src.x
  dst.prevY = src.y
  dst.worldOffX = src.worldOffX or 0
  dst.worldOffY = src.worldOffY or 0
  dst.rotWorld = src.rotWorld
  dst.rotWorldMix = src.rotWorldMix or 0
  dst.scale = src.scale or 1.0
  dst.zDepth = src.zDepth or 1.0
  dst.trailIntensity = src.trailIntensity or 0
  if dst.trail then
    dst.trailCount = 0
    dst.trailHead = 0
    dst.trailAcc = 0
  end
end

local function copyChainState(dst, src)
  dst.ang1 = src.ang1
  dst.vel1 = 0
  dst.ang2 = src.ang2
  dst.vel2 = 0
  dst.slack = src.slack
end

qa.BOSS2_SCENE_RIGS = {
  v1_boss2_monolith = {
    chestSplit = 1.0, coreOpen = 0.75, eyeLookX = 0.94, eyeLookY = 0.22,
    waistLean = 0.16, bodyLean = 0.16, waistTwistX = 0, shoulderShrug = 5, hipSway = 0, headTilt = 0.09,
    bodySquashX = 1.0, bodySquashY = 1.0, bodyDropY = 0, plateAngle = 0.4, rimFlash = 0,
    left  = { x = -112, y = 36, lift = -10, rot = -0.42, grip = 0.72, heat = 0.95, pose = "CLAW_RAKE", spread = 0.86, curl = 0.40, palmScale = 1.0, scale = 1.10, wristLagX =  1.5, wristLagY = -2.0 },
    right = { x =  112, y = 36, lift = -10, rot =  0.42, grip = 0.72, heat = 0.95, pose = "CLAW_RAKE", spread = 0.86, curl = 0.40, palmScale = 1.0, scale = 1.10, wristLagX = -1.5, wristLagY = -2.0 },
    wings = { flareL = 0.48, flareR = 0.48, dist = 10, elev = 0, spinMix = 0, heat = 0.65, shudder = 0.45 },
    spine = { gap = 3.4, tier1X = 0, tier2X = -1.0, spireX = -1.2, finialLagY = 0.8, cavityHeat = 0.65 },
    chains = { left = { ang1 = -0.14, ang2 = -0.18, slack = 0 }, right = { ang1 = 0.14, ang2 = 0.18, slack = 0 } },
    eye = { slitOpen = 0.75, lookX = 0.94, lookY = 0.22, flare = 0.45, crackGlow = 0.0 },
  },
  v1_boss2_monolith_slam = {
    chestSplit = 0.0, coreOpen = 0.65, eyeLookX = 0.96, eyeLookY = 0.14,
    waistLean = 0.22, bodyLean = 0.22, waistTwistX = 8, shoulderShrug = 5, hipSway = 0, headTilt = 0.12,
    bodySquashX = 1.15, bodySquashY = 0.85, bodyDropY = 0, plateAngle = 0.25, rimFlash = 0.25, impactTimer = 14,
    left  = { x = -86, y = 16, lift =  16, rot = -0.22, grip = 0.55, heat = 0.48, pose = "DORSAL", spread = 0.60, curl = 0.30, palmScale = 1.0, worldOffX =  22, worldOffY =   0, scale = 0.94, wristLagX =  1.2, wristLagY =  2.0 },
    right = { x =  10, y = 38, lift = -14, rot =  0.00, grip = 1.0,  heat = 1.0,  pose = "FIST",   spread = 0.16, curl = 0.92, palmScale = 1.0, worldOffX = -86, worldOffY = -36, rotWorld = math.pi, rotWorldMix = 1.0, scale = 1.12, wristLagX = -1.5, wristLagY = -4.2 },
    wings = { flareL = 0.28, flareR = 0.28, dist = 0, elev = 0, spinMix = 0, heat = 0.45, shudder = 0.65 },
    spine = { gap = 0.0, tier1X = 2.6, tier2X = 1.0, spireX = 0.8, finialLagY = -2.2, cavityHeat = 0.35 },
    chains = { left = { ang1 = 0.22, ang2 = 0.28, slack = 0 }, right = { ang1 = 0.26, ang2 = 0.34, slack = 0 } },
    eye = { slitOpen = 0.65, lookX = 0.96, lookY = 0.14, flare = 1.0, crackGlow = 0.0 },
  },
  v1_boss2_monolith_p3 = {
    chestSplit = 1.8, coreOpen = 0.96, eyeLookX = 0.96, eyeLookY = 0.12,
    waistLean = -0.20, bodyLean = -0.20, waistTwistX = -8, shoulderShrug = -8, hipSway = 0, headTilt = -0.11,
    bodySquashX = 0.96, bodySquashY = 1.04, bodyDropY = 0, plateAngle = 0.85, rimFlash = 0,
    left  = { x = -76, y = 26, lift =  2, rot =  0.22, grip = 0.68, heat = 0.55, pose = "DORSAL", spread = 0.56, curl = 0.36, palmScale = 1.0, worldOffX = -18, worldOffY =   0, scale = 0.96, wristLagX =  1.2, wristLagY = 1.0 },
    right = { x =   0, y =  2, lift = 28, rot =  0.00, grip = 0.96, heat = 1.0,  pose = "FIST",   spread = 0.12, curl = 0.94, palmScale = 1.0, worldOffX = -86, worldOffY = -42, rotWorld = math.pi, rotWorldMix = 0.92, scale = 1.18, zDepth = 1.0, wristLagX = -1.8, wristLagY = 3.5 },
    wings = { flareL = 0.14, flareR = -0.18, dist = 7, elev = 0, spinMix = 0, heat = 0.95, shudder = 0.25 },
    spine = { gap = 7.4, tier1X = -2.6, tier2X = -1.2, spireX = -0.8, finialLagY = 1.2, cavityHeat = 0.95 },
    chains = { left = { ang1 = -0.16, ang2 = -0.22, slack = 0 }, right = { ang1 = -0.12, ang2 = -0.18, slack = 0 } },
    eye = { slitOpen = 0.96, lookX = 0.96, lookY = 0.12, flare = 0.75, crackGlow = 1.0 },
  },
  v1_boss2_monolith_idle = {
    chestSplit = 0.0, coreOpen = 0.72, eyeLookX = 0.94, eyeLookY = 0.16,
    waistLean = 0.11, bodyLean = 0.11, waistTwistX = 3.0, shoulderShrug = 0, hipSway = -1.8, headTilt = 0.06,
    bodySquashX = 1.0, bodySquashY = 1.0, bodyDropY = 0, plateAngle = 0.35, rimFlash = 0,
    left  = { x = -76, y = 30, lift = -4, rot =  0.12, grip = 0.16, heat = 0.28, pose = "DORSAL",  spread = 0.68, curl = 0.22, palmScale =  1.0, wristLagX = 0, wristLagY = 0 },
    right = { x =  84, y = 22, lift =  6, rot = -0.18, grip = 0.42, heat = 0.42, pose = "PALM_UP", spread = 0.56, curl = 0.34, palmScale = -1.0, wristLagX = 0, wristLagY = 0 },
    wings = { flareL = 0.0, flareR = 0.0, dist = 0, elev = 0, spinMix = 0, heat = 0.28, shudder = 0 },
    spine = { gap = 0.0, tier1X = 1.0, tier2X = -0.9, spireX = -1.4, finialLagY = 0, cavityHeat = 0.30 },
    chains = { left = { ang1 = 0.04, ang2 = 0.06, slack = 0 }, right = { ang1 = 0.04, ang2 = 0.06, slack = 0 } },
    eye = { slitOpen = 0.72, lookX = 0.94, lookY = 0.16, flare = 0.15, crackGlow = 0.0 },
  },
  v1_boss2_monolith_clap = {
    chestSplit = 1.0, coreOpen = 0.92, eyeLookX = 0.92, eyeLookY = 0.08,
    waistLean = -0.14, bodyLean = -0.14, waistTwistX = 0, shoulderShrug = -7, hipSway = 0, headTilt = -0.08,
    bodySquashX = 1.0, bodySquashY = 1.0, bodyDropY = 0, plateAngle = 0.65, rimFlash = 0,
    left  = { x = -132, y = 11, lift = 24, rot = -0.44, grip = 0.08, heat = 0.95, pose = "CLAP_FLAT", spread = 0.78, curl = 0.08, palmScale = -1.0, worldOffX = -20, worldOffY = 0, scale = 1.14, wristLagX =  2.8, wristLagY = 1.2 },
    right = { x =  132, y = 11, lift = 24, rot =  0.44, grip = 0.08, heat = 0.95, pose = "CLAP_FLAT", spread = 0.78, curl = 0.08, palmScale = -1.0, worldOffX = -20, worldOffY = 0, scale = 1.14, wristLagX = -2.8, wristLagY = 1.2 },
    wings = { flareL = 0.55, flareR = 0.55, dist = 12, elev = 0, spinMix = 0, heat = 0.65, shudder = 0.15 },
    spine = { gap = 4.8, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 0.5, cavityHeat = 0.65 },
    chains = { left = { ang1 = -0.22, ang2 = -0.28, slack = 0 }, right = { ang1 = 0.22, ang2 = 0.28, slack = 0 } },
    eye = { slitOpen = 0.92, lookX = 0.92, lookY = 0.08, flare = 0.65, crackGlow = 0.0 },
  },
  v1_boss2_monolith_cataclysm = {
    chestSplit = 2.2, coreOpen = 1.0, eyeLookX = 0.90, eyeLookY = 0.10,
    waistLean = -0.10, bodyLean = -0.10, waistTwistX = 0, shoulderShrug = -9, hipSway = 0, headTilt = -0.05,
    bodySquashX = 1.0, bodySquashY = 1.0, bodyDropY = 0, plateAngle = 1.1, rimFlash = 0.18,
    left  = { x = 0, y = 6, lift = 6, rot = 0, grip = 0.10, heat = 1.0, pose = "POINT_CAST", spread = 0.64, curl = 0.12, palmScale = -1.0, worldOffX = -44, worldOffY = -76, rotWorld = 1.05 + math.pi, rotWorldMix = 1.0, scale = 1.14, zDepth = 1.0, wristLagX =  2.2, wristLagY = 1.5 },
    right = { x = 0, y = 6, lift = 6, rot = 0, grip = 0.10, heat = 1.0, pose = "POINT_CAST", spread = 0.64, curl = 0.12, palmScale = -1.0, worldOffX =  44, worldOffY =  76, rotWorld = 1.05,           rotWorldMix = 1.0, scale = 1.14, zDepth = 1.0, wristLagX = -2.2, wristLagY = 1.5 },
    wings = { flareL = 0.65, flareR = 0.65, dist = 18, elev = 0, spinMix = 0.45, heat = 1.0, shudder = 0.30 },
    spine = { gap = 7.2, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = -1.0, cavityHeat = 0.95 },
    chains = { left = { ang1 = -0.26, ang2 = -0.34, slack = 0 }, right = { ang1 = 0.26, ang2 = 0.34, slack = 0 } },
    eye = { slitOpen = 1.0, lookX = 0.90, lookY = 0.10, flare = 1.0, crackGlow = 1.0 },
  },
  v1_boss2_monolith_pillars = {
    chestSplit = 1.0, coreOpen = 0.85, eyeLookX = 0.90, eyeLookY = 0.14,
    waistLean = 0.16, bodyLean = 0.16, waistTwistX = 0, shoulderShrug = 5, hipSway = 0, headTilt = 0.08,
    bodySquashX = 1.0, bodySquashY = 1.0, bodyDropY = 0, plateAngle = 0.65, rimFlash = 0,
    left  = { x = -114, y = 36, lift = -10, rot = -0.42, grip = 0.72, heat = 0.95, pose = "CLAW_RAKE", spread = 0.86, curl = 0.40, palmScale = 1.0, scale = 1.10, wristLagX =  1.5, wristLagY = -2.0 },
    right = { x =  114, y = 36, lift = -10, rot =  0.42, grip = 0.72, heat = 0.95, pose = "CLAW_RAKE", spread = 0.86, curl = 0.40, palmScale = 1.0, scale = 1.10, wristLagX = -1.5, wristLagY = -2.0 },
    wings = { flareL = 0.48, flareR = 0.48, dist = 10, elev = 0, spinMix = 0, heat = 0.65, shudder = 0.45 },
    spine = { gap = 3.4, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 0.5, cavityHeat = 0.65 },
    chains = { left = { ang1 = -0.16, ang2 = -0.20, slack = 0 }, right = { ang1 = 0.16, ang2 = 0.20, slack = 0 } },
    eye = { slitOpen = 0.85, lookX = 0.90, lookY = 0.14, flare = 0.55, crackGlow = 0.0 },
  },
  v1_boss2_monolith_stagger = {
    chestSplit = 1.0, coreOpen = 1.0, eyeLookX = 0.65, eyeLookY = 0.25,
    waistLean = 0.24, bodyLean = 0.24, waistTwistX = 0, shoulderShrug = 10, hipSway = 0, headTilt = 0.14,
    bodySquashX = 1.0, bodySquashY = 1.0, bodyDropY = 12, plateAngle = 0.4, rimFlash = 0,
    left  = { x = -84, y = 38, lift = -12, rot = -0.35, grip = 0.35, heat = 0.15, pose = "LIMP", spread = 0.36, curl = 0.46, palmScale = 1.0, wristLagX = 0, wristLagY = -2.2 },
    right = { x =  84, y = 38, lift = -12, rot =  0.35, grip = 0.35, heat = 0.15, pose = "LIMP", spread = 0.36, curl = 0.46, palmScale = 1.0, wristLagX = 0, wristLagY = -2.2 },
    wings = { flareL = -0.28, flareR = -0.28, dist = -2, elev = 10, spinMix = 0, heat = 0.15, shudder = 0.95 },
    spine = { gap = 1.6, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 2.0, cavityHeat = 0.35 },
    chains = { left = { ang1 = -0.32, ang2 = -0.42, slack = 0.35 }, right = { ang1 = 0.32, ang2 = 0.42, slack = 0.35 } },
    eye = { slitOpen = 1.0, lookX = 0.65, lookY = 0.25, flare = 0.20, crackGlow = 0.0 },
  },
  v1_boss2_monolith_slags = {
    chestSplit = 1.0, coreOpen = 0.72, eyeLookX = 0.90, eyeLookY = 0.14,
    waistLean = 0.11, bodyLean = 0.11, waistTwistX = 3.0, shoulderShrug = 0, hipSway = -1.8, headTilt = 0.06,
    bodySquashX = 1.0, bodySquashY = 1.0, bodyDropY = 0, plateAngle = 0.55, rimFlash = 0,
    left  = { x = -76, y = 30, lift = -4, rot =  0.12, grip = 0.16, heat = 0.60, pose = "DORSAL",  spread = 0.68, curl = 0.22, palmScale =  1.0, wristLagX = 0, wristLagY = 0 },
    right = { x =  84, y = 22, lift =  6, rot = -0.18, grip = 0.42, heat = 0.74, pose = "PALM_UP", spread = 0.56, curl = 0.34, palmScale = -1.0, wristLagX = 0, wristLagY = 0 },
    wings = { flareL = 0.16, flareR = 0.16, dist = 3, elev = 0, spinMix = 0, heat = 0.65, shudder = 0 },
    spine = { gap = 3.4, tier1X = 1.0, tier2X = -0.9, spireX = -1.4, finialLagY = 0, cavityHeat = 0.65 },
    chains = { left = { ang1 = 0.06, ang2 = 0.08, slack = 0 }, right = { ang1 = 0.06, ang2 = 0.08, slack = 0 } },
    eye = { slitOpen = 0.72, lookX = 0.90, lookY = 0.14, flare = 0.20, crackGlow = 0.0 },
  },
}

function qa.applyBoss2RigState(b, sceneKey)
  local cfg = qa.BOSS2_SCENE_RIGS[sceneKey]
  if not b or not cfg then return false end

  b.chestSplit = cfg.chestSplit
  b.coreOpen = cfg.coreOpen
  b.eyeLookX = cfg.eyeLookX
  b.eyeLookY = cfg.eyeLookY
  b.waistLean = cfg.waistLean
  b.bodyLean = cfg.bodyLean
  b.waistTwistX = cfg.waistTwistX
  b.shoulderShrug = cfg.shoulderShrug
  b.hipSway = cfg.hipSway
  b.headTilt = cfg.headTilt
  b.bodySquashX = cfg.bodySquashX
  b.bodySquashY = cfg.bodySquashY
  b.bodyDropY = cfg.bodyDropY
  b.plateAngle = cfg.plateAngle
  b.rimFlash = cfg.rimFlash
  if cfg.impactTimer ~= nil then
    b.rigLastImpactTimer = cfg.impactTimer
  end

  if not b.gauntlets then
    b.gauntlets = { left = {}, right = {} }
  else
    if not b.gauntlets.left then b.gauntlets.left = {} end
    if not b.gauntlets.right then b.gauntlets.right = {} end
  end
  copyHandState(b.gauntlets.left, cfg.left)
  copyHandState(b.gauntlets.right, cfg.right)

  local wCfg = cfg.wings
  if wCfg then
    if not b.wings or #b.wings ~= 6 then
      b.wings = {
        { side = -1, tier = 1, baseAng = -0.75, ang = -0.75, orbitAng = 0.0000 },
        { side =  1, tier = 1, baseAng =  0.75, ang =  0.75, orbitAng = 1.0472 },
        { side = -1, tier = 2, baseAng = -0.40, ang = -0.40, orbitAng = 2.0944 },
        { side =  1, tier = 2, baseAng =  0.40, ang =  0.40, orbitAng = 3.1416 },
        { side = -1, tier = 3, baseAng =  0.22, ang =  0.22, orbitAng = 4.1888 },
        { side =  1, tier = 3, baseAng = -0.22, ang = -0.22, orbitAng = 5.2360 },
      }
    end
    for i = 1, 6 do
      local w = b.wings[i]
      local isLeft = (w.side == -1) or (w.side == nil and (i % 2 == 1))
      w.flare = isLeft and wCfg.flareL or wCfg.flareR
      w.dist = wCfg.dist
      w.elev = wCfg.elev
      w.spinMix = wCfg.spinMix
      w.heat = wCfg.heat
      w.shudder = wCfg.shudder
      w.zDepth = 1.0
    end
  end

  local sCfg = cfg.spine
  if sCfg then
    if not b.spine then b.spine = {} end
    local sp = b.spine
    sp.gap = sCfg.gap
    sp.tier1X = sCfg.tier1X
    sp.tier2X = sCfg.tier2X
    sp.spireX = sCfg.spireX
    sp.finialLagY = sCfg.finialLagY
    sp.finialVelY = 0
    sp.cavityHeat = sCfg.cavityHeat
  end

  local cCfg = cfg.chains
  if cCfg then
    if not b.chains then
      b.chains = { left = {}, right = {} }
    else
      if not b.chains.left then b.chains.left = {} end
      if not b.chains.right then b.chains.right = {} end
    end
    copyChainState(b.chains.left, cCfg.left)
    copyChainState(b.chains.right, cCfg.right)
  end

  local eCfg = cfg.eye
  if eCfg then
    if not b.eye then b.eye = {} end
    local ey = b.eye
    ey.slitOpen = eCfg.slitOpen
    ey.lookX = eCfg.lookX
    ey.lookY = eCfg.lookY
    ey.flare = eCfg.flare
    ey.crackGlow = eCfg.crackGlow
  end

  return true
end

local BOSS1_INTRO_SCENES = {
  v1_boss1_intro            = { progress = 0.73,  titleTimer = 97,  addShockwave = false, addBloodPools = false },
  v1_boss1_intro_transition = { progress = 0.12,  titleTimer = 0,   addShockwave = false, addBloodPools = false, cemeteryTransition = 0.42, addBanishedHorde = true },
  v1_boss1_intro_seal       = { progress = 0.15,  titleTimer = 0,   addShockwave = false, addBloodPools = false },
  v1_boss1_intro_emerge     = { progress = 0.445, titleTimer = 0,   addShockwave = false, addBloodPools = false },
  v1_boss1_intro_wings      = { progress = 0.65,  titleTimer = 126, addShockwave = false, addBloodPools = false },
  v1_boss1_intro_roar       = { progress = 0.888, titleTimer = 42,  addShockwave = true,  addBloodPools = false },
  v1_boss1_intro_skip       = { progress = 0.65,  titleTimer = 126, addShockwave = false, addBloodPools = false, forceSkipHint = true },
  v1_boss1_intro_end        = { progress = 0.97,  titleTimer = 0,   addShockwave = false, addBloodPools = true  },
}

local BOSS3_INTRO_SCENES = {
  v1_boss3_intro      = { progress = 0.78, titleTimer = 150, titleMaxTimer = 185 },
  v1_boss3_intro_act1 = { progress = 0.14, titleTimer = 0,   titleMaxTimer = 185 },
  v1_boss3_intro_act2 = { progress = 0.34, titleTimer = 0,   titleMaxTimer = 185 },
  v1_boss3_intro_act3 = { progress = 0.56, titleTimer = 0,   titleMaxTimer = 185 },
  v1_boss3_intro_act4 = { progress = 0.78, titleTimer = 150, titleMaxTimer = 185 },
  v1_boss3_intro_act5 = { progress = 0.95, titleTimer = 0,   titleMaxTimer = 185 },
}

local function applyBoss3IntroQaState(b, cfg, p)
  b.x = p.x + 230; b.y = p.y - 16; b.facing = -1
  b.actionState = "SPAWN_INTRO"
  b.introDuration = 420
  b.introTimer = 420 * (1 - cfg.progress)
  b.introAnimFrame = 45
  b.isTargetable = false
  b.walkPhase = 0; b.moveSpeedNorm = 0; b.jawDrop = 0; b.jawTarget = 0
  b.tilt = 0; b.scytheAngle = 0
  b.titleTimer = cfg.titleTimer; b.titleMaxTimer = cfg.titleMaxTimer
  b.hasTriggeredTitle = (cfg.titleTimer > 0)
  b.introBeatBell1 = true; b.introBeatPierce = true
  b.introBeatTear = true; b.introBeatStep = true
  b.introBeatTitle = true; b.introBeatLanterns = true; b.introBeatFinal = true
  if b.introThroneDebris then
    b.introThroneDebris.active = false
    b.introThroneDebris.fade = 0
  end
end

local BOSS3_ATTACK_SCENES = {
  v1_boss3_attack_cleave1 = true,
  v1_boss3_attack_cleave2_p3 = true,
  v1_boss3_attack_vortex = true,
  v1_boss3_attack_death_toll = true,
  v1_boss3_attack_triad = true,
  v1_boss3_attack_boomerang = true,
}

local function applyBoss3AttackQaState(scene, world, b, p, bossHazards)
  local isPortrait = love.graphics.getHeight() > love.graphics.getWidth()
  b.isTargetable = true
  b.isVulnerable = false
  b.titleTimer = 0
  b.enrageBarkSent = true
  b.phase3BarkSent = true
  b.collapseProgress = 0
  b.floatBob = 0
  b.walkPhase = 0
  b.moveSpeedNorm = 0
  b.walkFwdNorm = 0
  b.walkVertNorm = 0
  b.tilt = 0
  b.tiltTarget = 0
  b.scytheAngle = 0
  b.scytheTargetAngle = 0
  b.prevScytheAngle = 0
  b.crankAngle = 0
  b.jawDrop = 0
  b.jawTarget = 0
  b.clothWavePhase = 0.42
  b.orbitalHitCd = 99
  b.ghostTrail = {}
  b.afterImages = {}
  b.triadClones = {}
  b.lanterns = {}
  b.deathToll = nil
  b.boomerangScythe = nil
  b.isUnarmed = false
  world.bossTelegraphs = {}
  world.enemyBullets = {}

  b.x = isPortrait and (p.x + 18) or (p.x + 210)
  b.y = isPortrait and (p.y - 120) or (p.y - 8)
  b.facing = -1

  local a = b.attackAnim
  if not a then
    a = {}
    b.attackAnim = a
  end
  a.active = true
  a.aimLocal = 0
  a.pulseTimer = 0
  a.pulseDur = 16
  a.blend = 1.0
  a.spinAngle = 0
  a.spinSpeed = 0

  if scene == "v1_boss3_attack_cleave1" then
    b.isEnraged = false; b.hasEnraged = false; b.isPhase3 = false; b.hasDualScythes = false
    b.actionState = "DOUBLE_CLEAVE_ACTIVE"; b.cleaveStep = 15; b.actionTimer = 5
    b.hp = math.floor(b.maxHp * 0.82)
    a.skill = "DOUBLE_CLEAVE"; a.phase = "STRIKE"; a.t = 0.62; a.elapsed = 6.2; a.duration = 10; a.step = 1
    if bossHazards and bossHazards.addTelegraph then
      bossHazards.addTelegraph(world, {
        type = "SCYTHE_CLEAVE", x = b.x, y = b.y, angle = math.pi, radius = 180, arcHalf = math.pi * 0.52,
        timer = 6, maxTimer = 42, damage = 0, color = "#00cec9", boss = b, followBoss = true
      })
    end
  elseif scene == "v1_boss3_attack_cleave2_p3" then
    b.isEnraged = true; b.hasEnraged = true; b.isPhase3 = true; b.hasDualScythes = true
    b.actionState = "DOUBLE_CLEAVE_ACTIVE"; b.cleaveStep = 25; b.actionTimer = 5
    b.hp = math.floor(b.maxHp * 0.16)
    a.skill = "DOUBLE_CLEAVE"; a.phase = "STRIKE"; a.t = 0.52; a.elapsed = 6.2; a.duration = 12; a.step = 2
    if bossHazards and bossHazards.addTelegraph then
      bossHazards.addTelegraph(world, {
        type = "SCYTHE_CLEAVE", x = b.x, y = b.y, angle = math.pi - 0.38, radius = 215, arcHalf = math.pi * 0.55,
        timer = 6, maxTimer = 26, damage = 0, color = "#ff4757", boss = b, followBoss = true
      })
    end
  elseif scene == "v1_boss3_attack_vortex" then
    b.isEnraged = true; b.hasEnraged = true; b.isPhase3 = false; b.hasDualScythes = false
    b.actionState = "VORTEX_HARVEST"; b.actionTimer = 28
    b.hp = math.floor(b.maxHp * 0.36)
    a.skill = "VORTEX_HARVEST"; a.phase = "CHANNEL"; a.t = 0.62; a.elapsed = 46; a.duration = 75; a.step = 1
    a.spinAngle = 0.92; a.spinSpeed = 0.48
  elseif scene == "v1_boss3_attack_death_toll" then
    b.isEnraged = false; b.hasEnraged = false; b.isPhase3 = false; b.hasDualScythes = false
    b.actionState = "DEATH_TOLL_ACTIVE"
    b.hp = math.floor(b.maxHp * 0.72)
    a.skill = "DEATH_TOLL"; a.phase = "STRIKE"; a.t = 0.52; a.elapsed = 12.5; a.duration = 24; a.step = 1
    b.deathToll = {
      active = true, x = b.x, y = b.y - 210, bellAlpha = 1.0, bellScale = 1.0,
      chimeCount = 1, maxChimes = 3, chimesLeft = 2, nextChimeTimer = 50,
      rings = {
        { x = b.x, y = b.y, r = 185, radius = 185, maxR = 680, maxRadius = 680, baseGapAngle = 1.1, gapCount = 3, gapHalfWidth = 0.585, hitPlayer = false }
      }
    }
  elseif scene == "v1_boss3_attack_triad" then
    b.isEnraged = true; b.hasEnraged = true; b.isPhase3 = false; b.hasDualScythes = false
    b.actionState = "TRIAD_SLASH_ACTIVE"; b.triadPhase = 2; b.actionTimer = 7
    b.x = p.x + 215; b.y = p.y - 16; b.facing = -1
    b.hp = math.floor(b.maxHp * 0.34)
    a.skill = "PHANTOM_TRIAD_SLASH"; a.phase = "STRIKE"; a.t = 0.52; a.elapsed = 7.3; a.duration = 14; a.step = 1
    for c = 1, 2 do
      local ca = c * (math.pi * 2 / 3)
      local cx = p.x + math.cos(ca) * 215
      local cy = p.y + math.sin(ca) * 215
      b.triadClones[c] = {
        x = cx, y = cy, slashAngle = math.atan2(p.y - cy, p.x - cx),
        timer = 0, maxTimer = 36, strikeTimer = 10, strikeMaxTimer = 20,
        telegraphed = true, slashed = true, fadeTimer = 20, alpha = 0.90
      }
    end
  elseif scene == "v1_boss3_attack_boomerang" then
    b.isEnraged = true; b.hasEnraged = true; b.isPhase3 = false; b.hasDualScythes = false
    b.actionState = "BOOMERANG_ACTIVE"; b.actionTimer = 120; b.isUnarmed = true; b.unarmedDartTimer = 3
    b.hp = math.floor(b.maxHp * 0.32)
    a.skill = "SCYTHE_BOOMERANG"; a.phase = "UNARMED_CAST"; a.t = 0.35; a.elapsed = 60; a.duration = 180; a.step = 1
    a.pulseTimer = 10; a.pulseDur = 14
    b.boomerangScythe = {
      active = true,
      x = isPortrait and (b.x - 52) or (b.x - 210),
      y = isPortrait and (b.y + 130) or (b.y - 26),
      sx = b.x, sy = b.y, moveAngle = math.pi, angle = 1.1, phase = "GRINDING", state = "GRINDING",
      maxDist = 260, timer = 22, rot = 1.1, radius = 34, dartAcc = 10
    }
  end
end

local BOSS3_THRONE_SCENES = {
  v1_boss3_p3_throne_reassemble = true,
  v1_boss3_p3_throne_seated = true,
  v1_boss3_p3_throne_sweep = true,
  v1_boss3_p3_throne_orbit = true,
}

local function applyBoss3ThroneQaState(scene, world, b, p, bossHazards)
  local isPortrait = love.graphics.getHeight() > love.graphics.getWidth()
  b.titleTimer = 0
  b.enrageBarkSent = true
  b.phase3BarkSent = true
  b.collapseProgress = 0
  b.floatBob = 0
  b.walkPhase = 0
  b.moveSpeedNorm = 0
  b.walkFwdNorm = 0
  b.walkVertNorm = 0
  b.tilt = 0
  b.tiltTarget = 0
  b.scytheAngle = 0
  b.scytheTargetAngle = 0
  b.prevScytheAngle = 0
  b.crankAngle = 0
  b.jawDrop = 0
  b.jawTarget = 0
  b.clothWavePhase = 0.42
  b.orbitalHitCd = 99
  b.ghostTrail = {}
  b.afterImages = {}
  b.triadClones = {}
  b.lanterns = {}
  b.deathToll = nil
  b.boomerangScythe = nil
  b.isUnarmed = false
  world.bossTelegraphs = {}
  world.enemyBullets = {}

  b.isEnraged = true; b.hasEnraged = true; b.isPhase3 = true
  b.isVulnerable = false; b.facing = 1; b.knockbackMult = 0; b.cinematicCompletedPhase = 3

  local a = b.attackAnim
  if not a then
    a = {}
    b.attackAnim = a
  end

  if scene == "v1_boss3_p3_throne_reassemble" then
    b.x = isPortrait and p.x or (p.x + 200); b.y = isPortrait and (p.y - 150) or (p.y - 10)
    b.throneX = b.x; b.throneY = b.y
    b.isTargetable = false; b.hasDualScythes = false; b.isThronePhase = false
    b.throneState = "REASSEMBLING"; b.throneProgress = 0.48; b.throneSitBlend = 0.0
    b.throneLookBias = 0.0; b.thronePullIntensity = 0.0; b.thronePlayerDist = 200; b.throneFieldPhase = 0
    b.hp = math.floor(b.maxHp * 0.29); b.actionState = "THRONE_TRANSITION"
    a.active = false; a.skill = nil
    b.throneOrbitScythes = { active = false, timer = 0, maxTimer = 160, baseAngle = 0, angle = 0, radius = 135, orbAcc = 0 }
  elseif scene == "v1_boss3_p3_throne_seated" then
    b.x = isPortrait and p.x or (p.x + 270); b.y = isPortrait and (p.y - 270) or (p.y - 8)
    b.throneX = b.x; b.throneY = b.y
    b.isTargetable = true; b.hasDualScythes = true; b.isThronePhase = true
    b.throneState = "SEATED"; b.throneProgress = 1.0; b.throneSitBlend = 1.0
    b.throneLookBias = isPortrait and 0.0 or -0.85; b.thronePullIntensity = 0.52; b.thronePlayerDist = 270; b.throneFieldPhase = 48
    b.hp = math.floor(b.maxHp * 0.24); b.actionState = "THRONE_IDLE"
    a.active = false; a.skill = nil
    b.throneOrbitScythes = { active = false, timer = 0, maxTimer = 160, baseAngle = 0, angle = 0, radius = 135, orbAcc = 0 }
  elseif scene == "v1_boss3_p3_throne_sweep" then
    b.x = isPortrait and p.x or (p.x + 215); b.y = isPortrait and (p.y - 210) or (p.y - 8)
    b.throneX = b.x; b.throneY = b.y
    b.isTargetable = true; b.hasDualScythes = true; b.isThronePhase = true
    b.throneState = "SEATED"; b.throneProgress = 1.0; b.throneSitBlend = 1.0
    b.throneLookBias = isPortrait and 0.0 or -0.70; b.thronePullIntensity = 0.36; b.thronePlayerDist = 215; b.throneFieldPhase = 64
    b.hp = math.floor(b.maxHp * 0.22); b.actionState = "THRONE_DUAL_SWEEP_ACTIVE"; b.throneSweepStep = 15; b.actionTimer = 6
    a.active = true; a.skill = "THRONE_DUAL_SWEEP"; a.phase = "STRIKE"; a.t = 0.55; a.elapsed = 6.6; a.duration = 12; a.step = 1
    a.aimLocal = 0; a.blend = 1.0; a.pulseTimer = 0; a.pulseDur = 16; a.spinAngle = 0; a.spinSpeed = 0
    b.throneOrbitScythes = { active = false, timer = 0, maxTimer = 160, baseAngle = 0, angle = 0, radius = 135, orbAcc = 0 }
    if bossHazards and bossHazards.addTelegraph then
      bossHazards.addTelegraph(world, {
        type = "SCYTHE_CLEAVE", x = b.x, y = b.y,
        angle = isPortrait and (math.pi * 0.5) or math.pi,
        radius = 245, arcHalf = 1.44, timer = 6, maxTimer = 40, damage = 0, color = "#d9a84c",
        boss = b, followBoss = true
      })
    end
  elseif scene == "v1_boss3_p3_throne_orbit" then
    b.x = isPortrait and p.x or (p.x + 195); b.y = isPortrait and (p.y - 165) or (p.y - 6)
    b.throneX = b.x; b.throneY = b.y
    b.isTargetable = true; b.hasDualScythes = true; b.isThronePhase = true
    b.throneState = "SEATED"; b.throneProgress = 1.0; b.throneSitBlend = 1.0
    b.throneLookBias = isPortrait and 0.0 or -0.60; b.thronePullIntensity = 0.32; b.thronePlayerDist = 195; b.throneFieldPhase = 82
    b.hp = math.floor(b.maxHp * 0.18); b.actionState = "THRONE_ORBIT_ACTIVE"
    a.active = true; a.skill = "THRONE_ORBIT_SCYTHES"; a.phase = "CHANNEL"; a.t = 0.50; a.elapsed = 80; a.duration = 160; a.step = 1
    a.aimLocal = 0; a.blend = 1.0; a.pulseTimer = 0; a.pulseDur = 14; a.spinAngle = 0; a.spinSpeed = 0
    b.throneOrbitScythes = { active = true, timer = 80, maxTimer = 160, baseAngle = 0.55, angle = 0.55, radius = 230, orbAcc = 12 }
  end
end

local BOSS3_DEATH_SCENES = {
  v1_boss3_death_act1 = { progress = 0.14 },
  v1_boss3_death_act2 = { progress = 0.40 },
  v1_boss3_death_act3 = { progress = 0.68 },
  v1_boss3_death_act4 = { progress = 0.90 },
}

local BOSS1_DEATH_SCENES = {
  v1_boss1_death_agony   = { progress = 0.14 },
  v1_boss1_death_cloud   = { progress = 0.34 },
  v1_boss1_death_scatter = { progress = 0.66 },
  v1_boss1_death_fade    = { progress = 0.90 },
}

local function applyBoss1IntroQaState(b, cfg, p)
  b.x = p.x + 215; b.y = p.y - 18; b.facing = -1
  b.actionState = "SPAWN_INTRO"
  b.introDuration = 360
  b.introTimer = 360 * (1 - cfg.progress)
  b.introAnimFrame = 45
  b.isTargetable = false
  b.titleTimer = cfg.titleTimer
  b.titleMaxTimer = 180
  b.hasTriggeredTitle = cfg.titleTimer > 0
  b.hasRoared = cfg.progress >= 0.85
  b.introParticleAcc = 0
  b.introBeatBell = true
  b.introBeatSwarm = true
  b.introBeatCocoon = true
  b.introBeatEyes = true
  b.introBeatHeart = true
  b.introBeatTitle = true
  b.introBeatWings = true
  b.introBeatScythe = true
  b.introBeatRoar = true
  b.introBeatBloodPools = true
end

local BOSS2_INTRO_SCENES = {
  v1_boss2_intro_hands = { progress = 0.45,  titleTimer = 0,   addShockwave = false, addCrater = false },
  v1_boss2_intro_hoist = { progress = 0.72,  titleTimer = 135, addShockwave = false, addCrater = false },
  v1_boss2_intro_roar  = { progress = 0.895, titleTimer = 95,  addShockwave = true,  addCrater = false },
  v1_boss2_intro_scar  = { progress = 0.97,  titleTimer = 0,   addShockwave = false, addCrater = true  },
}

local BOSS2_DEATH_SCENES = {
  v1_boss2_death_act1        = { progress =  31 / 450, startPhase = 3 },
  v1_boss2_death_act1_crack  = { progress =  59 / 450, startPhase = 2 },
  v1_boss2_death_act2        = { progress = 166 / 450, startPhase = 1 },
  v1_boss2_death_act3        = { progress = 207 / 450, startPhase = 3 },
  v1_boss2_death_act3_pulse  = { progress = 239 / 450, startPhase = 2 },
  v1_boss2_death_act4_burial = { progress = 316 / 450, startPhase = 2 },
  v1_boss2_death_act4_mist   = { progress = 378 / 450, startPhase = 2, theme = "HIGHLANDS" },
  v1_boss2_death_act4        = { progress = 428 / 450, startPhase = 1, theme = "HIGHLANDS" },
}

local function applyBoss2DeathQaState(b, cfg, p)
  b.x = p.x + 195; b.y = p.y - 16; b.facing = -1
  b.hp = 0
  b.actionState = "DEATH_COLLAPSE"
  b.deathMaxTimer = 450
  b.deathTimer = 450 * (1 - cfg.progress)
  b.deathProgress = cfg.progress
  b.defeatProgress = cfg.progress
  b.deathStartPhase = cfg.startPhase or 3
  b.deathSeed = 2026
  b.deathPoolsLaid = true
  b.deathSkipping = false
  local ef = cfg.progress * 450
  local dm = b.deathMist or { active = true, intensity = 0, spread = 0, coldBlend = 0, seed = 2026 }
  dm.active = true
  if ef <= 79 then
    dm.intensity = 0; dm.spread = 0; dm.coldBlend = 0
  elseif ef <= 180 then
    local u = (ef - 79) / 101; u = u * u * (3 - 2 * u)
    dm.intensity = 0.12 * u; dm.spread = 0.18 * u; dm.coldBlend = 0.14 * u
  elseif ef <= 281 then
    local u = (ef - 180) / 101; u = u * u * (3 - 2 * u)
    dm.intensity = 0.12 + 0.14 * u; dm.spread = 0.18 + 0.20 * u; dm.coldBlend = 0.14 + 0.24 * u
  elseif ef < 322 then
    local u = (ef - 281) / 41; u = u * u * (3 - 2 * u)
    dm.intensity = 0.26 + 0.18 * u; dm.spread = 0.38 + 0.24 * u; dm.coldBlend = 0.38 + 0.26 * u
  elseif ef < 356 then
    local u = (ef - 322) / 34; u = u * u * (3 - 2 * u)
    dm.intensity = 0.44 + 0.56 * u; dm.spread = 0.62 + 0.38 * u; dm.coldBlend = 0.64 + 0.28 * u
  elseif ef <= 404 then
    local u = (ef - 356) / 48
    dm.intensity = 1.0; dm.spread = 1.0; dm.coldBlend = 0.92 + 0.08 * u
  else
    local u = math.max(0, math.min(1, (ef - 404) / 46)); u = u * u * (3 - 2 * u)
    dm.intensity = 1.0 - u; dm.spread = 1.0; dm.coldBlend = 1.0
  end
  b.deathMist = dm
  b.deathAnchorX = b.x
  b.deathAnchorY = b.y
  b.deathArenaSwapped = (cfg and cfg.theme == "HIGHLANDS") or (ef >= 372)
  b.deathBeatChainSnap = (ef >= 22)
  b.deathBeatEyeCrack = (ef >= 52)
  b.deathBeatHandsDrop = (ef >= 92)
  b.deathBeatWingsT1 = (ef >= 116)
  b.deathBeatWingsT2 = (ef >= 138)
  b.deathBeatWingsT3 = (ef >= 160)
  b.deathBeatReliquarySlam = (ef >= 198)
  b.deathBeatLastPulse = (ef >= 238)
  b.deathBeatSeal = (ef >= 286)
  b.deathBeatMistPeak = (ef >= 358)
  b.deathBeatFinalShut = (ef >= 384)
  b.isTargetable = false
  b.isVulnerable = false
  b.titleTimer = 0
  b.orbitals = {}
  b.pillars = {}
  b.thermalVents = {}
  b.deathLitocistos = {
    { relX =    0, relY = -114 },
    { relX = -102, relY =   48 },
    { relX =  104, relY =   44 },
  }
end

function qa.setupParityScene(scene, deps)
  if not qa.isParityScenario(scene) then return false end

  local TAU = math.pi * 2
  local cos, sin, floor = math.cos, math.sin, math.floor
  local progression = deps.progression
  local charSelectScreen = deps.charSelectScreen
  local talentsScreen = deps.talentsScreen
  local bestiaryScreen = deps.bestiaryScreen
  local achievementsScreen = deps.achievementsScreen
  local playerMod = deps.playerMod
  local worldMod = deps.worldMod
  local spawner = deps.spawner
  local pickups = deps.pickups
  local worldEvents = deps.worldEvents
  local bossHazards = deps.bossHazards
  local barks = deps.barks
  local abyssArena = deps.abyssArena
  local cam = deps.cam
  local input = deps.input
  local pauseModal = deps.pauseModal
  local chestModal = deps.chestModal
  local levelUpModal = deps.levelUpModal
  local gameOverModal = deps.gameOverModal
  local victoryModal = deps.victoryModal
  local deathAnimation = deps.deathAnimation
  local combat = deps.combat

  -- Altar (Character Select) Scenarios
  if scene == "v1_altar_roland_idle" then
    progression.resetInMemory()
    progression.recordRunProgress({ bossDefeated = 1 }, nil)
    for _ = 1, 5 do progression.recordCreatureKill("ZOMBIE") end
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(1250)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("KNIGHT", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("idle", { noAudio = true, silent = true })
    charSelectScreen.setDeterministicStageTime(1.2, 0)
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_roland_attack" then
    progression.resetInMemory()
    progression.recordRunProgress({ bossDefeated = 1 }, nil)
    for _ = 1, 5 do progression.recordCreatureKill("ZOMBIE") end
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(1250)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("KNIGHT", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("combat", { noAudio = true, silent = true, frame = 27 })
    charSelectScreen.setDeterministicStageTime(1.2, 27)
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_roland_power" then
    progression.resetInMemory()
    progression.recordRunProgress({ bossDefeated = 1 }, nil)
    for _ = 1, 5 do progression.recordCreatureKill("ZOMBIE") end
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(1250)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("KNIGHT", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("skill", { noAudio = true, silent = true, frame = 12 })
    charSelectScreen.setDeterministicStageTime(1.2, 12)
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_roland_mobile" then
    progression.resetInMemory()
    progression.recordRunProgress({ bossDefeated = 1 }, nil)
    for _ = 1, 5 do progression.recordCreatureKill("ZOMBIE") end
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(1250)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("KNIGHT", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("combat", { noAudio = true, silent = true, frame = 27 })
    charSelectScreen.setDeterministicStageTime(1.2, 27)
    charSelectScreen.setMobileSheetState("peek")
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_ignis_attack" then
    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(2400)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("MAGE", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("combat", { noAudio = true, silent = true, frame = 26 })
    charSelectScreen.setDeterministicStageTime(1.5, 26)
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_ignis_power" then
    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(2400)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("MAGE", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("skill", { noAudio = true, silent = true, frame = 36 })
    charSelectScreen.setDeterministicStageTime(1.5, 36)
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_kael_power" then
    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(2400)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("ROGUE", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("skill", { noAudio = true, silent = true, frame = 28 })
    charSelectScreen.setDeterministicStageTime(1.8, 28)
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_kragdor_idle" then
    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(2400)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("BARBARIAN", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("idle", { noAudio = true, silent = true })
    charSelectScreen.setDeterministicStageTime(1.1, 0)
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_kragdor_attack" then
    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(2400)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("BARBARIAN", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("combat", { noAudio = true, silent = true, frame = 24 })
    charSelectScreen.setDeterministicStageTime(1.1, 24)
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_kragdor_draw" then
    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(2400)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("BARBARIAN", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("combat", { noAudio = true, silent = true, frame = 24 })
    charSelectScreen.getStagePreview().setBarbarianThrowProgress(0.45)
    charSelectScreen.setDeterministicStageTime(1.1, 24)
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_kragdor_power" then
    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(2400)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("BARBARIAN", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("skill", { noAudio = true, silent = true, frame = 10 })
    charSelectScreen.setDeterministicStageTime(1.1, 10)
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_kragdor_mobile" then
    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(2400)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("BARBARIAN", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("skill", { noAudio = true, silent = true, frame = 10 })
    charSelectScreen.setDeterministicStageTime(1.1, 10)
    charSelectScreen.setMobileSheetState("peek")
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_valeria_attack" then
    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(2400)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("ALCHEMIST", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("combat", { noAudio = true, silent = true, frame = 26 })
    charSelectScreen.setDeterministicStageTime(1.4, 26)
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_locked_modal" then
    progression.resetInMemory()
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(800)
    charSelectScreen.setSelectedHeroKey("KNIGHT", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("idle", { noAudio = true, silent = true })
    charSelectScreen.setDeterministicStageTime(1.0, 0)
    charSelectScreen.openLockedHeroModal("MAGE")
    deps.setUiScreen("CHAR_SELECT")
    return true

  elseif scene == "v1_altar_mobile" then
    progression.resetInMemory()
    progression.recordRunProgress({ bossDefeated = 1 }, nil)
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(2400)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("MAGE", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("idle", { noAudio = true, silent = true })
    charSelectScreen.setDeterministicStageTime(1.2, 0)
    charSelectScreen.setMobileSheetState("half")
    deps.setUiScreen("CHAR_SELECT")
    return true

  -- Astrolabe Scenarios
  elseif scene == "v1_astrolabe_forge" or scene == "v1_astrolabe_blessings" then
    progression.resetInMemory()
    progression.setGold(3200)
    progression.buyTalent("damage", nil); progression.buyTalent("damage", nil); progression.buyTalent("crit", nil)
    progression.buyTalent("hp", nil); progression.buyTalent("armor", nil); progression.buyTalent("regen", nil)
    progression.buyTalent("magnet", nil); progression.buyTalent("gold", nil)
    progression.setGold(3200)
    talentsScreen.open(scene == "v1_astrolabe_blessings" and "damage" or "phoenix")
    talentsScreen.setForgeTab(scene == "v1_astrolabe_blessings" and "blessings" or "forge")
    talentsScreen.setDeterministicTime(1.2)
    deps.setUiScreen("TALENTS")
    return true

  -- Bestiary Scenarios
  elseif scene == "v1_bestiary_discovered" or scene == "v1_bestiary_locked" then
    progression.resetInMemory()
    for _ = 1, 14 do progression.recordCreatureKill("ZOMBIE") end
    for _ = 1, 5 do progression.recordCreatureKill("STALKER") end
    progression.recordCreatureKill("BLOOD_GARGOYLE")
    progression.recordCreatureKill("BOSS_1")
    progression.recordCreatureKill("BOSS_5")
    progression.recordCreatureKill("BOSS_2")
    progression.markAllBestiarySeen()
    bestiaryScreen.setCategory("ALL")
    if scene == "v1_bestiary_discovered" and qaCreatureOverride then
      progression.recordCreatureKill(qaCreatureOverride)
      bestiaryScreen.open(qaCreatureOverride)
    else
      bestiaryScreen.open(scene == "v1_bestiary_locked" and "BOSS_4" or "BOSS_1")
    end
    bestiaryScreen.setDeterministicTime(1.2)
    if qaFacingOverride then bestiaryScreen.setPreviewFacing(qaFacingOverride) end
    deps.setUiScreen("BESTIARY")
    return true

  -- Achievements & Journey Scenarios
  elseif scene == "v1_achievements_all" or scene == "v1_journey_monument" then
    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.devSeedMockBestRun()
    progression.setGold(5400)
    progression.markAllAchievementsSeen()
    achievementsScreen.open(scene == "v1_achievements_all" and "ALL" or "JOURNEY")
    achievementsScreen.setDeterministicTime(1.2)
    deps.setUiScreen("ACHIEVEMENTS")
    return true

  -- Gameplay Scenarios
  elseif scene == "v1_gameplay_horde_desktop" then
    deps.startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.auraLvl = 2; p.orbitals = 2
    playerMod.applyUpgradeEffect("hammer_crush", p)
    playerMod.applyUpgradeEffect("dmg", p)
    local types = { "ZOMBIE", "BAT", "SHIELDED", "GOLEM", "SHOOTER", "NECRO", "STALKER", "TRAIL_CRAWLER", "CRYPT_WEAVER" }
    for i = 1, 64 do
      local ang = (i / 64) * TAU + (i % 5) * 0.14
      local dist = 105 + (i % 7) * 40
      local e = spawner.spawnEnemy(world, worldMod, types[((i - 1) % #types) + 1], p.x + cos(ang) * dist, p.y + sin(ang) * dist, { isElite = (i % 14 == 0) })
      if i % 9 == 0 then e.hitFlash = 6 end
      if i % 6 == 0 then pickups.spawnGem(world, e.x + 12, e.y - 8, i % 15 == 0 and 15 or 4) end
    end
    pickups.spawnChest(world, p.x + 150, p.y - 95, true, "BOSS")
    world.grid:rebuild(world.enemies)
    world.seconds = 34; world.hordeSeconds = 34; world.waveLevel = 2; world.kills = 48; world.goldEarned = 95
    p.iFrames = 999999
    return true

  elseif scene == "v1_gameplay_desert_miniboss" then
    deps.startNewMatch("MAGE", { theme = "DESERT", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.hpRegen = 2
    playerMod.applyUpgradeEffect("staff_projectiles", p)
    playerMod.applyUpgradeEffect("staff_projectiles", p)
    playerMod.applyUpgradeEffect("dmg", p)
    local h1 = spawner.spawnEnemy(world, worldMod, "CHAOS_HERALD", p.x + 175, p.y - 65)
    local h2 = spawner.spawnEnemy(world, worldMod, "SEISMIC_SMASHER", p.x - 185, p.y - 45)
    local h3 = spawner.spawnEnemy(world, worldMod, "VOID_PRECURSOR", p.x + 25, p.y + 165)
    h1.skillCd = 4; h2.skillCd = 6; h3.skillCd = 8
    for i = 1, 30 do
      local ang = (i / 30) * TAU
      spawner.spawnEnemy(world, worldMod, i % 2 == 0 and "BASALT_GARGOYLE" or "RUNE_SCRIBE", p.x + cos(ang) * 235, p.y + sin(ang) * 190)
    end
    world.grid:rebuild(world.enemies)
    world.seconds = 142; world.hordeSeconds = 82; world.nextBossIdx = 5; world.waveLevel = 5; world.kills = 214
    p.iFrames = 999999
    return true

  elseif scene == "v1_gameplay_highlands_pickups" then
    deps.startNewMatch("ALCHEMIST", { theme = "HIGHLANDS", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.orbitals = 2; p.auraLvl = 3
    local pool = { "DULLAHAN_VANGUARD", "MAIDEN_THORNS", "MIRROR_BANSHEE", "CHAIN_FLAYER", "FORGE_PYREGUARD", "GRAVE_GORGON" }
    for i = 1, 36 do
      local ang = (i / 36) * TAU
      local dist = 135 + (i % 4) * 44
      spawner.spawnEnemy(world, worldMod, pool[((i - 1) % #pool) + 1], p.x + cos(ang) * dist, p.y + sin(ang) * dist, { isElite = (i % 10 == 0) })
    end
    world.acidPuddles[#world.acidPuddles + 1] = { x = p.x - 95, y = p.y + 40, radius = 42, life = 180, maxLife = 220, isAlchemist = true, isEvolved = true, damage = 15 }
    world.acidPuddles[#world.acidPuddles + 1] = { x = p.x + 115, y = p.y + 55, radius = 36, life = 160, maxLife = 220, isAlchemist = true, isEvolved = false, damage = 12 }
    world.acidPuddles[#world.acidPuddles + 1] = { x = p.x - 30, y = p.y - 110, radius = 38, life = 170, maxLife = 220, isFire = true, isIgnisStep = true, damage = 14 }
    pickups.spawnGem(world, p.x - 55, p.y - 35, 2)
    pickups.spawnGem(world, p.x - 25, p.y - 45, 4)
    pickups.spawnGem(world, p.x + 15, p.y - 45, 15)
    pickups.spawnGem(world, p.x + 55, p.y - 40, 80)
    pickups.spawnDrop(world, p.x - 75, p.y + 90, "HEART", 1)
    pickups.spawnDrop(world, p.x - 25, p.y + 95, "HEART", 2)
    pickups.spawnDrop(world, p.x + 25, p.y + 95, "GOLD", 4)
    pickups.spawnDrop(world, p.x + 75, p.y + 90, "GOLD", 18)
    pickups.spawnChest(world, p.x - 140, p.y - 75, true, "BOSS", { isResting = true })
    pickups.spawnChest(world, p.x + 160, p.y - 65, false, "MINI_BOSS", { isResting = true })
    world.grid:rebuild(world.enemies)
    world.seconds = 230; world.hordeSeconds = 170; world.nextBossIdx = 5; world.waveLevel = 7; world.kills = 412
    p.iFrames = 999999
    return true

  elseif scene == "v1_arena_ashlands" then
    deps.startNewMatch("MAGE", { theme = "ASHLANDS", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.auraLvl = 2
    p.orbitals = 2
    local pool = { "FORGE_PYREGUARD", "BASALT_GARGOYLE", "GOLEM", "EXPLODER", "CHAIN_FLAYER" }
    for i = 1, 28 do
      local ang = (i / 28) * TAU
      local dist = 130 + (i % 4) * 48
      spawner.spawnEnemy(world, worldMod, pool[((i - 1) % #pool) + 1], p.x + cos(ang) * dist, p.y + sin(ang) * dist, { isElite = (i % 9 == 0) })
    end
    local mb = spawner.spawnEnemy(world, worldMod, "ARTILLERY_MECH", p.x + 195, p.y - 70)
    if mb then mb.skillCd = 18 end
    world.grid:rebuild(world.enemies)
    world.seconds = 160; world.hordeSeconds = 152; world.nextBossIdx = 2; world.waveLevel = 5; world.kills = 248
    p.iFrames = 999999
    return true

  elseif scene == "v1_arena_sandworm" then
    deps.startNewMatch("KNIGHT", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.auraLvl = 2
    p.orbitals = 2
    world.grid:rebuild(world.enemies)
    world.seconds = 140; world.hordeSeconds = 140; world.nextBossIdx = 2; world.waveLevel = 4; world.kills = 198
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss5_apophis" then
    deps.startNewMatch("KNIGHT", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x, p.y = -112, 66
    p.facing = 1
    p.auraLvl = 2
    p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    local apophisMod = require("src.entities.bosses.apophis")
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "ACID_BILE_BARRAGE"; boss.actionTimer = 28; boss.maxActionTimer = 38
    boss.isTargetable = true; boss.isSubmerged = false; boss.phase = 1; boss.morphProgress = 0.0; boss.jawOpen = 0.90
    boss.hp = floor(boss.maxHp * 0.78)
    boss.x, boss.y, boss.facing = 68, 14, -1
    boss.sensoryPulse = 0.88
    boss.titleTimer = 0
    boss.craterA.open = 0; boss.craterA.targetOpen = 0
    boss.craterB.open = 0; boss.craterB.targetOpen = 0
    apophisMod.seedBodyBehindHead(boss, 70)
    bossHazards.addTelegraph(world, {
      type = "SAND_BOIL_BREACH", x = p.x + 12, y = p.y + 8, radius = 84,
      timer = 13, maxTimer = 46, lockFraction = 0.52, locked = true,
      damage = 0, boss = boss, followBoss = false, isPhase2 = false, morph = 0,
    })
    world.bossProjectiles = {
      {
        type = "BILE_LOB", x = -14, y = 44, startX = 42, startY = 22, startZ = 68, targetX = -76, targetY = 114,
        arcHeight = 88, arcZ = 72, radius = 12, impactRadius = 44, puddleRadius = 42, puddleLife = 230, puddleDmg = 10,
        damage = 28, life = 22, maxLife = 40, owner = boss,
      },
      {
        type = "BILE_LOB", x = -2, y = -8, startX = 42, startY = 22, startZ = 68, targetX = -46, targetY = 12,
        arcHeight = 76, arcZ = 66, radius = 11.5, impactRadius = 42, puddleRadius = 40, puddleLife = 230, puddleDmg = 10,
        damage = 28, life = 16, maxLife = 40, owner = boss,
      },
    }
    world.acidPuddles = {
      { x = -92, y = -46, radius = 42, life = 210, maxLife = 230, isEnemy = true, isCaustic = true, isApophisBile = true, color = "#44f05c", dmg = 10, tickTimer = 0, owner = boss },
      { x = 22, y = 134, radius = 44, life = 200, maxLife = 230, isEnemy = true, isCaustic = true, isApophisBile = true, color = "#44f05c", dmg = 10, tickTimer = 0, owner = boss },
    }
    do
      local gc = package.loaded["src.render.groundCracks"] or require("src.render.groundCracks")
      gc.addSandScar(-168, -42, 72, false, 11)
      local sOld = gc.addSandScar(152, -74, 68, false, 19)
      if sOld then sOld.life = 140 end
    end
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    world.seconds = 148; world.hordeSeconds = 140; world.nextBossIdx = 2; world.waveLevel = 4; world.kills = 212
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss5_apophis_p2" then
    deps.startNewMatch("MAGE", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x, p.y = -4, 58
    p.facing = 1
    p.auraLvl = 2
    p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    local apophisMod = require("src.entities.bosses.apophis")
    world.bossMode = true; world.bossIndex = 2
    boss.phase = 2; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.morphProgress = 1.0
    boss.hp = floor(boss.maxHp * 0.42)
    boss.actionState = "DUNE_LEAP"; boss.actionTimer = 7; boss.maxActionTimer = 46
    boss.isTargetable = true; boss.isSubmerged = false; boss.jawOpen = 0.0; boss.titleTimer = 0
    boss.leapStartX, boss.leapStartY = -178, 38
    boss.leapLandX, boss.leapLandY = 162, 186
    boss.leapCurveSide = 1
    apophisMod.resetCraterState(boss.craterA, -178, 56, 68, 28, 0.34, 0.0, 0.0, 14, 34)
    boss.craterA.collapseVel = 0.62
    apophisMod.resetCraterState(boss.craterB, 162, 204, 72, 29, 0.92, 1.0, 0.90, 48, 76)
    boss.craterB.collapseVel = 0.0
    apophisMod.applyLeapArcPose(boss, boss.leapStartX, boss.leapStartY, boss.leapLandX, boss.leapLandY, apophisMod.evalLeapProg(0.85), 140)
    bossHazards.addTelegraph(world, {
      type = "SAND_LEAP_LAND", startX = boss.leapStartX, startY = boss.leapStartY + 10,
      x = boss.leapLandX, y = boss.leapLandY + 10, radius = 104,
      timer = 7, maxTimer = 74, damage = 0, boss = boss, followBoss = false, isPhase2 = true, morph = 1.0,
    })
    world.acidPuddles = {
      { x = -76, y =  63, radius = 38, seed = 11.4, life = 220, maxLife = 240, isEnemy = true, isCaustic = true, isApophisBile = true, color = "#44f05c", dmg = 12, tickTimer = 0, owner = boss },
      { x = -16, y = 131, radius = 46, seed = 29.7, life = 230, maxLife = 240, isEnemy = true, isCaustic = true, isApophisBile = true, color = "#44f05c", dmg = 12, tickTimer = 0, owner = boss },
      { x =  73, y = 130, radius = 35, seed = 47.2, life = 235, maxLife = 240, isEnemy = true, isCaustic = true, isApophisBile = true, color = "#44f05c", dmg = 12, tickTimer = 0, owner = boss },
    }
    world.damageTexts = {}
    do
      local gc = package.loaded["src.render.groundCracks"] or require("src.render.groundCracks")
      local sOld1 = gc.addSandScar(-210, -24, 76, true, 23)
      if sOld1 then sOld1.life = 280 end
      local sOld2 = gc.addSandScar(185, 22, 72, true, 31)
      if sOld2 then sOld2.life = 220 end
    end
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    world.seconds = 172; world.hordeSeconds = 140; world.nextBossIdx = 2; world.waveLevel = 4; world.kills = 244
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss5_apophis_quicksand" then
    deps.startNewMatch("KNIGHT", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x, p.y = -88, 52
    p.facing = 1
    p.auraLvl = 2
    p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    local apophisMod = require("src.entities.bosses.apophis")
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "QUICKSAND_MAW"; boss.actionTimer = 84; boss.maxActionTimer = 189
    boss.isTargetable = true; boss.isSubmerged = false; boss.phase = 1; boss.morphProgress = 0.0; boss.jawOpen = 0.95
    boss.hp = floor(boss.maxHp * 0.72)
    boss.x, boss.y, boss.facing = 62, 16, -1
    boss.angle = math.pi
    boss.titleTimer = 0
    boss.craterA.open = 0; boss.craterA.targetOpen = 0
    boss.craterB.open = 0; boss.craterB.targetOpen = 0
    apophisMod.seedBodyBehindHead(boss, 38)
    boss.quicksandMaw = {
      active = true, x = boss.x - 18, y = boss.y + 8,
      radius = 250, biteRadius = 95,
      timer = 84, maxTimer = 189,
      progress = 0.56, breakProgress = 0.64,
      isPhase2 = false, windup = false,
    }
    -- Two juvenile STALKER brood spawns (scale 0.85): 1 EXPOSED + 1 EMERGE_WINDUP w/ golden sand trail
    for k, pos in ipairs({ { -118, -56 }, { 88, 122 } }) do
      local br = spawner.spawnEnemy(world, worldMod, "STALKER", pos[1], pos[2], { hpMult = 0.45 })
      if br then
        br.isApophisBrood = true; br.scale = 0.85; br.xp = 0; br.ownerBoss = boss
        br.facing = (pos[1] < 0) and 1 or -1
        if k == 1 then
          br.stalkerState = "EXPOSED"; br.stalkerTimer = 150; br.dashState = "chase"; br.isTargetable = true
        else
          br.stalkerState = "EMERGE_WINDUP"; br.stalkerTimer = 14; br.stalkerWindupMax = 36
          br.dashState = "aim"; br.dashAngle = -2.4; br.isTargetable = false
          br.burrowTrail = {
            { x = 150, y = 166, r = 12, ang = -2.4, life = 34, maxLife = 54 },
            { x = 132, y = 153, r = 13, ang = -2.4, life = 40, maxLife = 54 },
            { x = 114, y = 140, r = 13, ang = -2.4, life = 46, maxLife = 54 },
            { x = 98,  y = 129, r = 14, ang = -2.4, life = 52, maxLife = 54 },
          }
        end
      end
    end
    -- Spiral SANDSTONE_SHARD + BILE_SHARD radiating around the quicksand maw
    world.bossProjectiles = {
      { type = "SANDSTONE_SHARD", x = 118, y = -26, vx = 0, vy = 0, radius = 8.5, damage = 0, life = 120, maxLife = 150, angle = 0.4,  spinSpeed = 0.14, color = "#ddb474", owner = boss },
      { type = "SANDSTONE_SHARD", x = 14,  y = -88, vx = 0, vy = 0, radius = 8.5, damage = 0, life = 120, maxLife = 150, angle = 1.6,  spinSpeed = 0.14, color = "#ddb474", owner = boss },
      { type = "SANDSTONE_SHARD", x = -48, y = 112, vx = 0, vy = 0, radius = 8.5, damage = 0, life = 120, maxLife = 150, angle = 2.8,  spinSpeed = 0.14, color = "#ddb474", owner = boss },
      { type = "SANDSTONE_SHARD", x = 156, y = 78,  vx = 0, vy = 0, radius = 8.5, damage = 0, life = 120, maxLife = 150, angle = 4.1,  spinSpeed = 0.14, color = "#ddb474", owner = boss },
      { type = "BILE_SHARD",      x = -34, y = -18, vx = 0, vy = 0, radius = 7.5, damage = 0, life = 120, maxLife = 140, angle = -2.6, color = "#44f05c", isPhase2 = true, owner = boss },
      { type = "BILE_SHARD",      x = 126, y = 24,  vx = 0, vy = 0, radius = 7.5, damage = 0, life = 120, maxLife = 140, angle = 0.0,  color = "#44f05c", isPhase2 = true, owner = boss },
      { type = "BILE_SHARD",      x = 32,  y = 116, vx = 0, vy = 0, radius = 7.5, damage = 0, life = 120, maxLife = 140, angle = 1.7,  color = "#44f05c", isPhase2 = true, owner = boss },
    }
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    world.seconds = 160; world.hordeSeconds = 140; world.nextBossIdx = 2; world.waveLevel = 4; world.kills = 230
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss5_apophis_cataclysm" then
    deps.startNewMatch("MAGE", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x, p.y = -82, 74
    p.facing = 1
    p.auraLvl = 2
    p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    local apophisRenderer = require("src.render.bosses.apophisRenderer")
    world.bossMode = true; world.bossIndex = 2
    boss.phase = 2; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.morphProgress = 1.0
    boss.hp = floor(boss.maxHp * 0.38)
    boss.x, boss.y, boss.facing = 68, 92, -1
    boss.actionState = "CATACLYSM_BREACH_STRIKE"; boss.actionTimer = 14; boss.maxActionTimer = 26
    boss.isTargetable = true; boss.isSubmerged = false; boss.jawOpen = 0.94; boss.hoodFlare = 1.22; boss.titleTimer = 0
    boss.isCataclysmActive = true
    boss.desertCataclysm = {
      active = true, cx = 0, cy = 84, radius = 400,
      alpha = 1.0, stormPhase = 0.8, tickTimer = 0, isPhase2 = true,
    }
    boss.cataclysmBoltTimer = 11; boss.cataclysmBoltMax = 14
    boss.cataclysmBoltX = -72; boss.cataclysmBoltY = 104; boss.cataclysmBoltSeed = 3
    boss.craterA = { x = boss.x, y = boss.y + 42, rx = 76, ry = 30, open = 1.0, targetOpen = 1.0 }
    boss.craterB = { x = boss.x, y = boss.y + 42, rx = 70, ry = 29, open = 0.0, targetOpen = 0.0 }
    apophisRenderer.buildPoseChain(boss.segments, "breach_upright", { x = boss.x, y = boss.y - 26, facing = -1, phase = 0.25 })
    bossHazards.addTelegraph(world, {
      type = "SAND_BOIL_BREACH", x = -72, y = 104, radius = 94,
      timer = 12, maxTimer = 38, lockFraction = 0.52, locked = true,
      damage = 0, boss = boss, followBoss = false, isPhase2 = true, morph = 1.0,
    })
    world.bossProjectiles = {
      { type = "BILE_SHARD", x = 14,  y = 48,  vx = 0, vy = 0, radius = 7.5, damage = 0, life = 120, maxLife = 135, angle = -2.4, color = "#44f05c", isPhase2 = true, owner = boss },
      { type = "BILE_SHARD", x = 144, y = 114, vx = 0, vy = 0, radius = 7.5, damage = 0, life = 120, maxLife = 135, angle = 0.3,  color = "#44f05c", isPhase2 = true, owner = boss },
      { type = "BILE_SHARD", x = 44,  y = 174, vx = 0, vy = 0, radius = 7.5, damage = 0, life = 120, maxLife = 135, angle = 1.9,  color = "#44f05c", isPhase2 = true, owner = boss },
    }
    world.acidPuddles = {
      { x = -8, y = 166, radius = 44, life = 220, maxLife = 240, isEnemy = true, isCaustic = true, isApophisBile = true, color = "#44f05c", dmg = 13, tickTimer = 0, owner = boss },
      { x = 146, y = 54, radius = 46, life = 230, maxLife = 240, isEnemy = true, isCaustic = true, isApophisBile = true, color = "#44f05c", dmg = 13, tickTimer = 0, owner = boss },
    }
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    world.seconds = 192; world.hordeSeconds = 140; world.nextBossIdx = 2; world.waveLevel = 4; world.kills = 276
    cam.combatZoomMult = (cam.viewH > cam.viewW) and 0.78 or 0.84
    cam.setZoom(cam.baseZoom * cam.combatZoomMult)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss5_apophis_death_agony" then
    deps.startNewMatch("KNIGHT", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x, p.y = -126, 74
    p.facing = 1
    p.auraLvl = 2
    p.orbitals = 2
    p.iFrames = 999999
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    local apophisMod = require("src.entities.bosses.apophis")
    local arMod = require("src.render.bosses.apophisRenderer")
    local mats = require("src.render.bosses.apophisMaterials")
    world.bossMode = true; world.bossIndex = 2; world.waveLevel = 4; world.kills = 295
    world.seconds = 208; world.hordeSeconds = 140; world.nextBossIdx = 2
    boss.phase = 2; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.morphProgress = 1.0
    boss.hp = 0; boss.actionState = "DEATH_COLLAPSE"; boss.isTargetable = false; boss.isSubmerged = false
    boss.deathMaxTimer = 390; boss.deathTimer = 335; boss.deathProgress = 0.141; boss.defeatProgress = 0.141
    boss.deathAct = 1; boss.deathCascadeSeg = 0
    boss.x, boss.y, boss.facing = 44, 26, -1
    boss.jawOpen = 1.0; boss.hoodFlare = 1.30; boss.sensoryPulse = 0.85; boss.titleTimer = 0
    boss.deathAnchorX = 44; boss.deathAnchorY = 26
    boss.deathStorm = { active = true, intensity = 0.16, wallProgress = 0.0, ashBlend = 0.0, lightningFrac = 0.0, windAngle = -0.22, seed = 101 }
    boss.craterA.open = 0; boss.craterA.targetOpen = 0
    boss.craterB.open = 0; boss.craterB.targetOpen = 0
    apophisMod.seedBodyBehindHead(boss, 0)
    if boss.segments then
      for i = 1, 10 do
        if boss.segments[i] then
          boss.segments[i].z = mats.lerp(104, 0, ((i - 1) / 9) ^ 0.90)
          boss.segments[i].submerged = false
        end
      end
      arMod.BODY_PARTS.recomputeProjectedChain(boss.segments)
      if boss.segments[5] then
        combat.addHitParticles(world, boss.segments[5].x, boss.segments[5].y - (boss.segments[5].z or 0) * 0.6, "#44f05c", 10)
      end
    end
    cam.cinematic.isCinematic = true
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 1.0
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    return true

  elseif scene == "v1_boss5_apophis_death" then
    deps.startNewMatch("KNIGHT", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x, p.y = -112, 82
    p.facing = 1
    p.auraLvl = 2
    p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    local apophisMod = require("src.entities.bosses.apophis")
    local gcMod = require("src.render.groundCracks")
    local arMod = require("src.render.bosses.apophisRenderer")
    world.bossMode = true; world.bossIndex = 2
    boss.phase = 2; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.morphProgress = 1.0
    boss.hp = 0; boss.actionState = "DEATH_COLLAPSE"; boss.isTargetable = false; boss.isSubmerged = false
    boss.deathMaxTimer = 390; boss.deathTimer = 203; boss.deathProgress = 0.48; boss.defeatProgress = 0.48; boss.deathAct = 2; boss.deathCascadeSeg = 14
    boss.x, boss.y, boss.facing = 36, 36, -1
    boss.deathAnchorX = boss.x; boss.deathAnchorY = boss.y
    boss.deathStorm = { active = true, intensity = 0.52, wallProgress = 0.14, ashBlend = 0, lightningFrac = 0, windAngle = -0.22, seed = 101 }
    boss.jawOpen = 0.42; boss.hoodFlare = 1.02; boss.titleTimer = 0
    boss.craterA.open = 0; boss.craterA.targetOpen = 0
    boss.craterB.open = 0; boss.craterB.targetOpen = 0
    apophisMod.seedBodyBehindHead(boss, 0)
    for i = 1, 16 do
      local s = boss.segments and boss.segments[i]
      if s then s.z = 0; s.submerged = false end
    end
    if boss.segments then arMod.BODY_PARTS.recomputeProjectedChain(boss.segments) end
    gcMod.clearGroundCraters()
    if boss.segments then
      local s2, s8, s14 = boss.segments[2], boss.segments[8], boss.segments[14]
      if s2 then gcMod.addSandScar(s2.x, s2.y + 10, 96, true, 101) end
      if s8 then gcMod.addSandScar(s8.x, s8.y + 12, 80, true, 107) end
      if s14 then gcMod.addSandScar(s14.x, s14.y + 8, 68, true, 113) end
    end
    for i = 8, 11 do
      local s = boss.segments and boss.segments[i]
      if s then
        combat.addHitParticles(world, s.x, s.y, "#efe2c4", 3)
        combat.addHitParticles(world, s.x, s.y, "#3c2848", 2)
        combat.addHitParticles(world, s.x, s.y, "#44f05c", 3)
      end
    end
    local s8 = boss.segments and boss.segments[8]
    bossHazards.addShockwave(world, { x = (s8 and s8.x) or 140, y = (s8 and s8.y) or 36, radius = 118, maxRadius = 290, speed = 0.01, damage = 0, color = "#44f05c", colorRgb = "68, 240, 92", aspectY = 0.58 })
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    world.seconds = 212; world.hordeSeconds = 140; world.nextBossIdx = 2; world.waveLevel = 4; world.kills = 295
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss5_apophis_death_storm" then
    deps.startNewMatch("KNIGHT", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x, p.y = -90, 56
    p.facing = 1
    p.auraLvl = 2
    p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    local apophisMod = require("src.entities.bosses.apophis")
    local arMod = require("src.render.bosses.apophisRenderer")
    world.bossMode = true; world.bossIndex = 2
    boss.phase = 2; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.morphProgress = 1.0
    boss.hp = 0; boss.actionState = "DEATH_COLLAPSE"; boss.isTargetable = false; boss.isSubmerged = false
    boss.deathMaxTimer = 390; boss.deathTimer = 144; boss.deathProgress = 0.63; boss.defeatProgress = 0.63; boss.deathAct = 3; boss.deathCascadeSeg = 16
    boss.x, boss.y, boss.facing = 40, 30, -1
    boss.jawOpen = 0.20; boss.hoodFlare = 0.88; boss.titleTimer = 0
    boss.deathAnchorX = boss.x; boss.deathAnchorY = boss.y
    boss.deathStorm = { active = true, intensity = 0.96, wallProgress = 0.64, ashBlend = 0.55, lightningFrac = 0.72, windAngle = -0.22, seed = 101 }
    boss.craterA.open = 0; boss.craterA.targetOpen = 0
    boss.craterB.open = 0; boss.craterB.targetOpen = 0
    apophisMod.seedBodyBehindHead(boss, 0)
    for i = 1, 16 do
      local s = boss.segments and boss.segments[i]
      if s then s.z = -10; s.submerged = false end
    end
    if boss.segments then arMod.BODY_PARTS.recomputeProjectedChain(boss.segments) end
    cam.cinematic.isCinematic = true
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 1.0
    world._canSkipBoss5Death = true
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    world.seconds = 216; world.hordeSeconds = 140; world.nextBossIdx = 2; world.waveLevel = 4; world.kills = 295
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss5_apophis_death_reveal" then
    deps.startNewMatch("KNIGHT", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x, p.y = -62, 48
    p.facing = 1
    p.auraLvl = 2
    p.orbitals = 2
    p.iFrames = 999999
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    local apophisMod = require("src.entities.bosses.apophis")
    local gcMod = require("src.render.groundCracks")
    local wavesMod = require("src.systems.waves")
    world.bossMode = true; world.bossIndex = 2; world.bossesDefeated = 1; world.nextBossIdx = 2
    world.waveLevel = 4; world.kills = 295; world.seconds = 219; world.hordeSeconds = 140
    boss.phase = 2; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.morphProgress = 1.0
    boss.hp = 0; boss.actionState = "DEATH_COLLAPSE"; boss.isTargetable = false; boss.isSubmerged = false
    boss.x, boss.y = 58, 8
    boss.deathAnchorX, boss.deathAnchorY = boss.x, boss.y
    boss.deathArenaSwapped = false
    gcMod.clearGroundCraters()
    gcMod.addSandScar(boss.x, boss.y + 8, 88, true, 101)
    gcMod.addSandScar(p.x, p.y + 8, 72, true, 107)
    apophisMod.performDeathArenaSwap(world, p, boss, cam, true)
    boss.dead = true; boss.actionState = "DEAD"
    wavesMod.onBossDefeated(world, deps.worldMod, spawner, boss, nil)
    if world.chests and world.chests[1] then
      world.chests[1].isResting = true
      world.chests[1].z = 0
      world.chests[1].vz = 0
    end
    world.boss5PostDeathStorm = { timer = 26, maxTimer = 36, ashBlend = 1.0, seed = 101, isP2 = true, x = boss.x, y = boss.y }
    if world.activeBark then
      world.activeBark.timer = 2.6
    end
    cam.cinematic.isCinematic = false
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 0
    cam.followTarget((p.x + boss.x) * 0.5, (p.y + boss.y) * 0.5)
    return true

  elseif scene == "v1_boss5_apophis_banner" then
    deps.startNewMatch("KNIGHT", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    local introMod = require("src.render.bosses.apophisIntro")
    p.x, p.y = -110, 88; p.vx = 0; p.vy = 0; p.facing = 1
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.x, boss.y, boss.facing = 58, 32, -1
    boss.actionState = "SPAWN_INTRO"
    boss.introDuration = 360
    boss.introTimer = 360 * (1 - 0.70)
    boss.introAnimFrame = 45
    boss.isTargetable = false; boss.isSubmerged = false
    boss.hasTriggeredTitle = true; boss.titleTimer = 105; boss.titleMaxTimer = 180
    boss.introBeat1 = true; boss.introBeat2 = true; boss.introBeatTitle = true; boss.introBeat3 = true
    local fZoom, fX, fY = introMod.getIntroFraming(boss, cam.baseZoom, cam.viewW, cam.viewH)
    cam.cinematic.isCinematic = true
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 1.0
    cam.cinematic.bossZoom = fZoom; cam.cinematic.panX = fX; cam.cinematic.panY = fY
    cam.setZoom(fZoom); cam.followTarget(fX, fY)
    barks.clear(world)
    world.waveAnnouncement = nil
    world.lastAnnouncedWaveIndex = world.waveLevel or 1
    world.grid:rebuild(world.enemies)
    world.seconds = 140; world.hordeSeconds = 140; world.nextBossIdx = 2; world.waveLevel = 4; world.kills = 200
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss5_apophis_cinematic" then
    deps.startNewMatch("MAGE", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    local apophisMod = require("src.entities.bosses.apophis")
    p.x, p.y = -115, 76; p.vx = 0; p.vy = 0; p.facing = 1
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.x, boss.y, boss.facing = 36, 16, -1
    boss.actionState = "CHASE"; boss.phase = 1; boss.hp = floor(boss.maxHp * 0.46)
    boss.isTargetable = true; boss.isSubmerged = false; boss.titleTimer = 0; boss.jawOpen = 0.85; boss.hoodFlare = 1.20
    boss.morphProgress = 0.55; boss.transformationProgress = 0.55
    boss.craterA.open = 0; boss.craterA.targetOpen = 0; boss.craterB.open = 0; boss.craterB.targetOpen = 0
    apophisMod.seedBodyBehindHead(boss, 34)
    boss._ecdiseBaseCaptured = false
    apophisMod.applyEcdiseCinematicPose(boss, 82 / 165, 0.55, 45)
    local pc = {
      boss = boss, phase = 2, titleKey = "match.phase.ecdysis",
      color = { 68/255, 240/255, 92/255 }, hex = "#44f05c",
      duration = 165, elapsed = 82, morphProgress = 0.55,
      climaxTriggered = false, startedAudio = true, cameraInitialized = true,
    }
    world.phaseCinematic = pc; boss.phaseCinematic = pc
    cam.cinematic.isCinematic = true; cam.cinematic.returningToPlayer = false; cam.cinematic.letterboxProgress = 1.0
    local z = cam.baseZoom * 1.10
    cam.cinematic.bossZoom = z; cam.cinematic.panX = boss.x + 62; cam.cinematic.panY = boss.y - 12
    cam.setZoom(z); cam.followTarget(boss.x + 62, boss.y - 12)
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    world.seconds = 168; world.hordeSeconds = 140; world.nextBossIdx = 2; world.waveLevel = 4; world.kills = 238
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss5_apophis_submerged" then
    deps.startNewMatch("KNIGHT", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x, p.y = -76, 36; p.vx = 0; p.vy = 0; p.facing = 1; p.auraLvl = 2; p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "BURROW_CHASE"; boss.actionTimer = 36; boss.maxActionTimer = 48
    boss.isSubmerged = true; boss.isTargetable = false; boss.isEnraged = false; boss.phase = 1
    boss.hp = floor(boss.maxHp * 0.78); boss.titleTimer = 0
    boss.x, boss.y, boss.facing = 68, 22, -1
    boss.angle = math.pi - 0.14
    boss.crestTrailCount = 0
    if not boss.crestTrail or #boss.crestTrail < 26 then
      boss.crestTrail = {}
      for k = 1, 26 do boss.crestTrail[k] = { x = 0, y = 0, r = 24, ang = 0, age = 0 } end
    end
    for k = 1, 22 do
      local u = (k - 1) / 21
      local back = (22 - k) * 12
      local node = boss.crestTrail[k]
      node.x = boss.x + back
      node.y = boss.y + math.sin(u * math.pi * 1.9) * 34 + (1 - u) * 12
      node.r = 16 + u * 30
      node.ang = math.pi - 0.14
      node.age = (22 - k) * 2.0
    end
    boss.crestTrailCount = 22
    cam.cinematic.isCinematic = false; cam.cinematic.returningToPlayer = false; cam.cinematic.letterboxProgress = 0
    local isMobSub = cam.viewH > cam.viewW
    if isMobSub then
      cam.setZoom(cam.baseZoom * 0.72)
      cam.followTarget(p.x + 148, p.y + 8)
    else
      cam.resetZoom()
      cam.followTarget(p.x + 124, p.y + 4)
    end
    barks.trigger(world, 5, "SPAWN", nil, cam)
    world.grid:rebuild(world.enemies)
    world.seconds = 152; world.hordeSeconds = 140; world.nextBossIdx = 2; world.waveLevel = 4; world.kills = 218
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss5_apophis_exposed" then
    deps.startNewMatch("MAGE", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    local apophisMod = require("src.entities.bosses.apophis")
    p.x, p.y = -88, 38; p.vx = 0; p.vy = 0; p.facing = 1; p.auraLvl = 2; p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 5, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.phase = 2; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.morphProgress = 1.0
    boss.hp = floor(boss.maxHp * 0.38); boss.titleTimer = 0
    boss.actionState = "STAGGERED_EXPOSED"; boss.actionTimer = 140; boss.maxActionTimer = 210
    boss.isTargetable = true; boss.isSubmerged = false; boss.isExposed = true; boss.damageTakenMult = 1.35
    boss.x, boss.y, boss.facing = 58, 22, -1; boss.angle = math.pi; boss.jawOpen = 0.18; boss.hoodFlare = 0.88
    boss.craterA.open = 0; boss.craterA.targetOpen = 0; boss.craterB.open = 0; boss.craterB.targetOpen = 0
    apophisMod.seedBodyBehindHead(boss, 6)
    cam.cinematic.isCinematic = false; cam.cinematic.returningToPlayer = false; cam.cinematic.letterboxProgress = 0
    cam.resetZoom(); cam.followTarget(p.x + 28, p.y + 8)
    barks.trigger(world, 5, "ENRAGE", nil, cam)
    world.grid:rebuild(world.enemies)
    world.seconds = 186; world.hordeSeconds = 140; world.nextBossIdx = 2; world.waveLevel = 4; world.kills = 264
    p.iFrames = 999999
    return true

  elseif scene == "boss5_intro_approach_qa" or scene == "boss5_intro_trail_closeup_qa" or scene == "boss5_intro_breach_qa" or scene == "boss5_live_anim_qa" or scene == "boss5_live_states_qa" or scene == "boss5_tail_whip_qa" or scene == "boss5_eggs_qa" or scene == "boss5_outcrops_qa" or scene == "boss5_ring_qa" or scene == "boss5_coil_dash_qa" or scene == "boss5_leap_f1_qa" or scene == "boss5_flip_fade_qa" then
    qa.clearBoss5LiveCache()
    return true

  elseif scene == "boss2_pillars_qa" then
    qa.clearBoss2PropsCache()
    return true

  elseif scene == "v1_gameplay_blood_altar" then
    deps.startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.auraLvl = 2
    local altar = worldEvents.spawnBloodAltar(world, p, 95, nil)
    altar.state = "ACTIVE"; altar.timer = 6.4; altar.maxTimer = 10.0; altar.outOfCircleGrace = 1.5
    for i = 1, 45 do
      local ang = (i / 45) * TAU
      local d = 155 + (i % 5) * 40
      spawner.spawnEnemy(world, worldMod, i % 3 == 0 and "SHIELDED" or "ZOMBIE", altar.x + cos(ang) * d, altar.y + sin(ang) * d)
    end
    world.grid:rebuild(world.enemies)
    world.seconds = 104; world.hordeSeconds = 104; world.waveLevel = 4; world.nextBossIdx = 5; world.kills = 162
    p.iFrames = 999999
    return true

  elseif scene == "v1_gameplay_mobile" then
    deps.startNewMatch("ALCHEMIST", { theme = "SANCTUARY", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.orbitals = 2
    for i = 1, 36 do
      local ang = (i / 36) * TAU
      local dist = 115 + (i % 4) * 42
      spawner.spawnEnemy(world, worldMod, i % 3 == 0 and "PLAGUE_APOTHECARY" or "TOLL_BELLRINGER", p.x + cos(ang) * dist, p.y + sin(ang) * dist)
    end
    pickups.spawnChest(world, p.x + 85, p.y - 120, true, "BOSS")
    pickups.spawnGem(world, p.x - 45, p.y + 45, 15)
    world.grid:rebuild(world.enemies)
    input.stick.active = true; input.stick.mode = "floating"
    input.stick.startX, input.stick.startY = 82, 710; input.stick.curX, input.stick.curY = 122, 682
    input.stick.normMag = 0.85; input.x, input.y = 0.72, -0.68
    world.seconds = 195; world.hordeSeconds = 135; world.nextBossIdx = 5; world.waveLevel = 6; world.kills = 310
    p.iFrames = 999999
    return true

  -- Boss Scenarios
  elseif BOSS1_INTRO_SCENES[scene] then
    local cfg = BOSS1_INTRO_SCENES[scene]
    local introMod = require("src.render.bosses.vampireLordIntro")
    local envMod = require("src.render.environment")
    local world
    local p
    if cfg.cemeteryTransition then
      local arenaObstacles = require("src.world.arenaObstacles")
      deps.startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true })
      world = deps.getWorld()
      p = playerMod.player
      local cx, cy = arenaObstacles.findClearPosition("CEMETERY", p.x, p.y, 16)
      p.x = cx; p.y = cy
      p.vx = 0; p.vy = 0; p.facing = 1
      local hordeSpecs = {
        { "ZOMBIE",       115, -55 },
        { "BAT",          155,  62 },
        { "SHIELDED",     245, -72 },
        { "NECRO",        185,  88 },
        { "CRYPT_WEAVER",  68, -92 },
        { "ZOMBIE",        35,  96 },
        { "BAT",          265,  42 },
        { "ZOMBIE",       -45, -78 },
        { "SHIELDED",     135, -108 },
        { "CRYPT_WEAVER", -58,  72 },
      }
      for i = 1, #hordeSpecs do
        local sp = hordeSpecs[i]
        spawner.spawnEnemy(world, worldMod, sp[1], p.x + sp[2], p.y + sp[3])
      end
      spawner.dissolveHordeForBoss(world, p, { id = 1 }, combat)
      for idx, de in ipairs(world.dyingEnemies or {}) do
        local frac = 0.34 + ((idx - 1) % 4) * 0.14
        de.timer = (de.maxTimer or 48) * frac
        de.vx = 0; de.vy = 0
      end
      world.arenaTheme = "VAMPIRE"
      envMod.setThemeImmediate("CEMETERY")
      envMod.warmup("CEMETERY", cam)
      envMod.transitionTo("VAMPIRE", 105, cam, 0)
      envMod.setTransitionProgress(cfg.cemeteryTransition, 0)
    else
      deps.startNewMatch("KNIGHT", { theme = "VAMPIRE", sandboxMode = true, noInitialWave = true })
      world = deps.getWorld()
      p = playerMod.player
      p.vx = 0; p.vy = 0; p.facing = 1
    end
    local boss = spawner.spawnBoss(world, p, 1, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 1
    applyBoss1IntroQaState(boss, cfg, p)
    if not cfg.cemeteryTransition then
      envMod.clearBloodSplats()
    end
    if cfg.addBloodPools then
      local pools = require("src.entities.bosses.vampireLord").INTRO_BLOOD_POOLS
      for i = 1, #pools do
        local pool = pools[i]
        envMod.addBloodSplat(boss.x + pool.dx, boss.y + introMod.MIRROR_Y + pool.dy, nil, boss, {
          bloodType = "CRIMSON",
          baseType = "BOSS_1",
          bossId = 1,
          isBoss = true,
          radius = 26,
          scale = pool.scale,
          archetype = pool.arch,
          angle = pool.angle,
          jitter = pool.jitter,
        })
      end
    end
    if cfg.addShockwave then
      bossHazards.addShockwave(world, {
        x = boss.x, y = boss.y + introMod.MIRROR_Y,
        radius = 115, maxRadius = 310, speed = 0, damage = 0, knockback = 0,
        aspectY = introMod.MIRROR_ASPECT_Y, thickness = 3.8,
        color = "#ff1744", colorRgb = "255, 23, 68",
        visualHidden = true,
      })
    end
    local fZoom, fX, fY = introMod.getIntroFraming(boss, cam.baseZoom, cam.viewW, cam.viewH, p)
    cam.cinematic.isCinematic = true
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 1.0
    cam.cinematic.bossZoom = fZoom
    cam.cinematic.panX = fX
    cam.cinematic.panY = fY
    cam.setZoom(fZoom)
    cam.followTarget(fX, fY)
    barks.clear(world)
    world.bossIntroSkipHintForce = (cfg.forceSkipHint == true)
    world.waveAnnouncement = nil
    world.lastAnnouncedWaveIndex = world.waveLevel or 1
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif BOSS1_DEATH_SCENES[scene] then
    local cfg = BOSS1_DEATH_SCENES[scene]
    deps.startNewMatch("KNIGHT", { theme = "VAMPIRE", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x = 0; p.y = 18; p.vx = 0; p.vy = 0; p.facing = 1; p.iFrames = 999999
    local boss = spawner.spawnBoss(world, p, 1, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 1
    boss.x = p.x + 115; boss.y = p.y - 14; boss.facing = -1
    boss.hp = 0
    boss.actionState = "DEATH_COLLAPSE"
    boss.deathMaxTimer = 300
    boss.deathTimer = 300 * (1 - cfg.progress)
    boss.deathProgress = cfg.progress
    boss.defeatProgress = cfg.progress
    boss.deathSeed = 1337
    boss.deathBeatCloud = (cfg.progress >= 0.20)
    boss.deathBeatScatter = (cfg.progress >= 0.45)
    boss.deathBeatFade = (cfg.progress >= 0.85)
    boss.deathPoolsLaid = (cfg.progress >= 0.45)
    boss.isTargetable = false
    boss.isVulnerable = false
    boss.titleTimer = 0
    local envMod = require("src.render.environment")
    envMod.clearBloodSplats()
    if cfg.progress >= 0.45 then
      local by = boss.y + 14
      envMod.addBloodSplat(boss.x, by, nil, boss, {
        bloodType = "CRIMSON", baseType = "BOSS_1", bossId = 1, isBoss = true,
        radius = 28, scale = 1.00, archetype = 0, angle = 0.2, jitter = 5,
      })
      envMod.addBloodSplat(boss.x + 28, by + 10, nil, boss, {
        bloodType = "CRIMSON", baseType = "BOSS_1", bossId = 1, isBoss = true,
        radius = 24, scale = 0.78, archetype = 1, angle = 1.15, jitter = 8,
      })
      envMod.addBloodSplat(boss.x - 26, by + 8, nil, boss, {
        bloodType = "CRIMSON", baseType = "BOSS_1", bossId = 1, isBoss = true,
        radius = 22, scale = 0.74, archetype = 0, angle = -0.75, jitter = 8,
      })
    end
    local isPortrait = cam.viewH > cam.viewW
    local zStart = isPortrait and 0.96 or 1.00
    local zPeak  = isPortrait and 1.04 or 1.12
    local zWide  = isPortrait and 0.82 or 0.86
    local zMult
    if cfg.progress < 0.25 then
      local u = cfg.progress / 0.25
      u = u * u * (3 - 2 * u)
      zMult = zStart + (zPeak - zStart) * u
    else
      local u = math.min(1, (cfg.progress - 0.25) / 0.75)
      u = u * u * (3 - 2 * u)
      zMult = zPeak + (zWide - zPeak) * u
    end
    local fZoom = cam.baseZoom * zMult
    cam.cinematic.isCinematic = true
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 1.0
    cam.cinematic.bossZoom = fZoom
    cam.cinematic.panX = boss.x
    cam.cinematic.panY = boss.y
    cam.setZoom(fZoom)
    cam.followTarget(boss.x, boss.y)
    barks.clear(world)
    world.waveAnnouncement = nil
    world.lastAnnouncedWaveIndex = world.waveLevel or 1
    world.grid:rebuild(world.enemies)
    return true

  elseif scene == "v1_boss1_combat" then
    deps.startNewMatch("KNIGHT", { theme = "VAMPIRE", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.auraLvl = 3; p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 1, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 1
    boss.actionState = "CHASE"; boss.isTargetable = true
    boss.isEnraged = true; boss.hasEnraged = true; boss.hp = floor(boss.maxHp * 0.36)
    boss.x = p.x + 150; boss.y = p.y - 35; boss.facing = -1
    boss.titleTimer = 0
    bossHazards.addTelegraph(world, { type = "SCYTHE_CLEAVE", x = boss.x, y = boss.y, angle = math.pi * 0.9, radius = 155, arcHalf = math.pi * 0.38, timer = 40, maxTimer = 60, damage = 45, color = "#ff4757" })
    bossHazards.addTelegraph(world, { type = "MIST_DASH_LANE", x = boss.x, y = boss.y + 45, angle = math.pi, length = 280, width = 68, timer = 22, maxTimer = 40 })
    barks.trigger(world, 1, "ENRAGE", nil)
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss1_mist_combat" then
    deps.startNewMatch("KNIGHT", { theme = "VAMPIRE", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.auraLvl = 2; p.orbitals = 2
    p.x = 0; p.y = 34; p.vx = 0; p.vy = 0; p.facing = 1
    local boss = spawner.spawnBoss(world, p, 1, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 1
    boss.isEnraged = true; boss.hasEnraged = true; boss.enrageBarkSent = true; boss.hp = floor(boss.maxHp * 0.38)
    boss.titleTimer = 0
    boss.actionState = "MIST_DASH"; boss.mistState = "DASHING"; boss.isTargetable = false
    boss.mistAngle = math.pi * 0.88
    boss.x = p.x + 88; boss.y = p.y - 34; boss.facing = -1
    boss.mistDashDuration = 28; boss.actionTimer = 14.5; boss.mistDashProgress = 0.48; boss.mistSpeedFrac = 1.08
    boss.crimsonCage = {
      x = p.x, y = p.y, radius = 152, minRadius = 128, life = 52, maxLife = 92,
      gapAngle = -0.35, gapHalf = 0.64, rotSpeed = 0.012, batCount = 14, hitCd = 0
    }
    boss._qaMistTrail = {
      { x = 0, y = 0, facing = -1, angle = boss.mistAngle, speedFrac = 1.05, isEnraged = true, life = 15, maxLife = 16 },
      { x = 0, y = 0, facing = -1, angle = boss.mistAngle, speedFrac = 0.98, isEnraged = true, life = 13, maxLife = 16 },
      { x = 0, y = 0, facing = -1, angle = boss.mistAngle, speedFrac = 0.90, isEnraged = true, life = 11, maxLife = 16 },
      { x = 0, y = 0, facing = -1, angle = boss.mistAngle, speedFrac = 0.82, isEnraged = true, life = 9, maxLife = 16 },
      { x = 0, y = 0, facing = -1, angle = boss.mistAngle, speedFrac = 0.74, isEnraged = true, life = 7, maxLife = 16 },
      { x = 0, y = 0, facing = -1, angle = boss.mistAngle, speedFrac = 0.66, isEnraged = true, life = 5, maxLife = 16 },
    }
    boss.afterimages = boss._qaMistTrail
    boss.afterImages = boss._qaMistTrail
    barks.clear(world)
    world.waveAnnouncement = nil
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss2_death_matrix" then
    qa.clearBoss2DeathMatrixCache()
    return true

  elseif scene == "v1_boss2_death_relic" then
    local pickupsMod = require("src.systems.pickups")
    deps.startNewMatch("KNIGHT", { theme = "HIGHLANDS", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    local isPortrait = cam.viewH > cam.viewW
    if isPortrait then
      p.x = 0; p.y = -96
    else
      p.x = -215; p.y = 32
    end
    p.vx = 0; p.vy = 0; p.facing = 1; p.iFrames = 999999
    world.bossMode = false
    world.currentBoss = nil
    world.isWavePaused = true
    world.waitingForBossChest = true
    world.bossesDefeated = 3
    world.boss2RelicRemains = nil
    world.boss2PostDeathMist = {
      x = 0, y = -16, facing = -1,
      deathStartPhase = 3, deathSeed = 2026,
      timer = 36, maxTimer = 45, coldBlend = 1.0,
    }
    pickupsMod.spawnChest(world, 0, -16 + 56, true, "BOSS")
    barks.trigger(world, 2, "DEFEAT", nil, cam)
    if world.activeBark then world.activeBark.timer = 180; world.activeBark.maxTimer = 240 end
    cam.cinematic.isCinematic = false
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 0
    cam.setZoom(cam.baseZoom * (isPortrait and 0.78 or 0.92))
    cam.followTarget(isPortrait and 0 or -20, isPortrait and 12 or 46)
    world.waveAnnouncement = nil
    world.lastAnnouncedWaveIndex = world.waveLevel or 1
    return true

  elseif BOSS2_DEATH_SCENES[scene] then
    local cfg = BOSS2_DEATH_SCENES[scene]
    local sceneTheme = cfg.theme or "MONOLITH"
    deps.startNewMatch("KNIGHT", { theme = sceneTheme, sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x = 0; p.y = 18; p.vx = 0; p.vy = 0; p.facing = 1; p.iFrames = 999999
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    for i = #world.enemies, 1, -1 do
      if world.enemies[i] and world.enemies[i].isBossSubTarget then
        table.remove(world.enemies, i)
      end
    end
    world.grid:rebuild(world.enemies)
    applyBoss2DeathQaState(boss, cfg, p)
    cam.cinematic.isCinematic = true
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 1.0
    local isPortrait = cam.viewH > cam.viewW
    local zMult = isPortrait and ((cfg.progress < 0.22) and 0.98 or 0.82) or ((cfg.progress < 0.22) and 1.05 or 0.88)
    cam.cinematic.bossZoom = cam.baseZoom * zMult
    cam.cinematic.panX = boss.x
    cam.cinematic.panY = boss.y - 10
    cam.setZoom(cam.cinematic.bossZoom)
    cam.followTarget(boss.x, boss.y - 10)
    barks.clear(world)
    world.waveAnnouncement = nil
    world.lastAnnouncedWaveIndex = world.waveLevel or 1
    return true

  elseif BOSS2_INTRO_SCENES[scene] then
    local cfg = BOSS2_INTRO_SCENES[scene]
    local introMod = require("src.render.bosses.abyssalMonolithIntro")
    local gc = require("src.render.groundCracks")
    deps.startNewMatch("KNIGHT", { theme = "MONOLITH", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.vx = 0; p.vy = 0; p.facing = 1
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.x = p.x + 170; boss.y = p.y - 20; boss.facing = -1
    boss.actionState = "SPAWN_INTRO"
    boss.introDuration = 360
    boss.introTimer = 360 * (1 - cfg.progress)
    boss.introAnimFrame = 45
    boss.isTargetable = false
    boss.hasStartedIntro = true
    boss.hasEmergedSfx = cfg.progress >= 0.275
    boss.hasTriggeredTitle = cfg.titleTimer > 0
    boss.hasRoared = cfg.progress >= 0.875
    boss.introBeatTear = true
    boss.introBeatHandL = true
    boss.introBeatEye = true
    boss.introBeatHandR = true
    boss.introBeatHoist1 = true
    boss.introBeatCircuit = true
    boss.introBeatTitle = true
    boss.introBeatBreakout = true
    boss.introBeatWings = true
    boss.introBeatRoar = true
    boss.introBeatCrater = true
    boss.titleTimer = cfg.titleTimer
    boss.titleMaxTimer = 180
    for i, o in ipairs(boss.orbitals or {}) do
      local ang = ((i - 1) / math.max(1, #boss.orbitals)) * TAU + 0.45
      o.angle = ang; o.orbitAngle = ang; o.dist = 114; o.isTargetable = false
      o.x = boss.x + cos(ang) * 114
      o.y = boss.y + sin(ang) * 114
    end
    gc.clearGroundCraters()
    if cfg.addCrater then
      local cr = gc.addGroundCrater(boss.x, boss.y + introMod.FISSURE_Y, math.pi * 0.5, 86, 3, false, 0)
      if cr then cr.life = cr.maxLife * 0.85 end
    end
    if cfg.addShockwave then
      bossHazards.addShockwave(world, {
        x = boss.x, y = boss.y + introMod.FISSURE_Y,
        radius = 95, maxRadius = 360, speed = 0, damage = 0,
        aspectY = 0.42, thickness = 3.2,
        color = "#e67e22", colorRgb = "230, 126, 34",
      })
    end
    local fZoom, fX, fY = introMod.getIntroFraming(boss, cam.baseZoom, cam.viewW, cam.viewH)
    cam.cinematic.isCinematic = true
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 1.0
    cam.cinematic.bossZoom = fZoom
    cam.cinematic.panX = fX
    cam.cinematic.panY = fY
    cam.setZoom(fZoom)
    cam.followTarget(fX, fY)
    barks.clear(world)
    world.waveAnnouncement = nil
    world.lastAnnouncedWaveIndex = world.waveLevel or 1
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss2_monolith" then
    deps.startNewMatch("ALCHEMIST", { theme = "MONOLITH", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.orbitals = 2
    p.facing = 1
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "PROPAGATING_SURGE"; boss.actionTimer = 32; boss.surgeMaxTimer = 41; boss.maxActionTimer = 41
    boss.isTargetable = true; boss.hasTransitionedP2 = true; boss.phase = 2; boss.isEnraged = true
    boss.enrageBarkSent = true
    boss.hp = floor(boss.maxHp * 0.48)
    boss.x = p.x + 160; boss.y = p.y - 20; boss.facing = -1
    boss.titleTimer = 0
    qa.applyBoss2RigState(boss, scene)
    for i, o in ipairs(boss.orbitals or {}) do
      local ang = ((i - 1) / math.max(1, #boss.orbitals)) * (math.pi * 2) + 0.9
      o.angle = ang; o.orbitAngle = ang; o.dist = 114; o.isTargetable = true
      o.x = boss.x + math.cos(ang) * 114
      o.y = boss.y + math.sin(ang) * 114
    end
    boss.thermalVents[1] = { x = p.x - 120, y = p.y + 70, radius = 32, life = 500, maxLife = 660, active = true, pulsePhase = 0 }
    bossHazards.addTelegraph(world, { type = "FALLING_ROCK", x = p.x - 95, y = p.y - 80, radius = 44, timer = 16, maxTimer = 52, damage = 65 })
    bossHazards.addTelegraph(world, { type = "FISSURE_NODE", x = p.x - 45, y = p.y + 100, originX = boss.x, originY = boss.y, radius = 30, timer = 22, maxTimer = 52, damage = 57 })
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss2_monolith_slam" then
    deps.startNewMatch("KNIGHT", { theme = "MONOLITH", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.facing = 1
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "POST_ATTACK_RECOVERY"; boss.actionTimer = 20
    boss.isTargetable = true; boss.phase = 1
    boss.hp = floor(boss.maxHp * 0.85)
    boss.x = p.x + 150; boss.y = p.y - 10; boss.facing = -1
    boss.titleTimer = 0
    boss.impactSkill = "TECTONIC_SLAM"; boss.impactTimer = 14; boss.impactMaxTimer = 18; boss.impactHand = 1
    boss.aimAngle = math.pi; boss.impactAngle = math.pi
    qa.applyBoss2RigState(boss, scene)
    local gc = require("src.render.groundCracks")
    gc.clearGroundCraters()
    gc.addGroundCrater(boss.x - 78, boss.y + 18, math.pi, 78, 3, false, 0)
    bossHazards.addTelegraph(world, { type = "FALLING_ROCK", x = p.x - 110, y = p.y - 60, radius = 44, timer = 10, maxTimer = 52, damage = 65 })
    local ox, oy = boss.x - 40, boss.y + 40
    for n = 1, 3 do
      local nx, ny = ox - 56, oy + 26
      bossHazards.addTelegraph(world, { type = "FISSURE_NODE", x = nx, y = ny, originX = ox, originY = oy, radius = 30, timer = 12 + n * 6, maxTimer = 52, damage = 57, nodeIndex = n })
      ox, oy = nx, ny
    end
    for i, o in ipairs(boss.orbitals or {}) do
      local ang = ((i - 1) / math.max(1, #boss.orbitals)) * (math.pi * 2) + 0.5
      o.angle = ang; o.orbitAngle = ang; o.dist = 114; o.isTargetable = true
      o.hp = (i == 2) and floor(o.maxHp * 0.40) or o.maxHp
      o.x = boss.x + math.cos(ang) * 114
      o.y = boss.y + math.sin(ang) * 114
    end
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss2_monolith_p3" then
    deps.startNewMatch("MAGE", { theme = "MONOLITH", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.facing = 1
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "WINDUP_SLAM"; boss.currentSkill = "TECTONIC_SLAM"; boss.actionTimer = 14; boss.maxActionTimer = 45
    boss.aimAngle = math.pi; boss.aimLocked = true
    boss.isTargetable = true; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.isPhase3 = true; boss.phase = 3
    boss.enrageBarkSent = true; boss.phase3BarkSent = true
    boss.hp = floor(boss.maxHp * 0.18)
    boss.x = p.x + 150; boss.y = p.y - 16; boss.facing = -1
    boss.titleTimer = 0
    boss.impactHand = -1
    qa.applyBoss2RigState(boss, scene)
    boss.meltTrail = {
      { x = boss.x + 120, y = boss.y + 42, r = 24, life = 34, maxLife = 78 },
      { x = boss.x + 68,  y = boss.y + 40, r = 24, life = 54, maxLife = 78 },
      { x = boss.x + 22,  y = boss.y + 42, r = 24, life = 70, maxLife = 78 },
    }
    for i, o in ipairs(boss.orbitals or {}) do
      local ang = ((i - 1) / math.max(1, #boss.orbitals)) * (math.pi * 2) + 0.65
      o.angle = ang; o.orbitAngle = ang; o.dist = 114; o.isTargetable = true
      o.hp = (i == 1) and floor(o.maxHp * 0.18) or ((i == 2) and floor(o.maxHp * 0.42) or floor(o.maxHp * 0.78))
      o.x = boss.x + math.cos(ang) * 114
      o.y = boss.y + math.sin(ang) * 114
    end
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss2_monolith_idle" then
    deps.startNewMatch("KNIGHT", { theme = "MONOLITH", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.facing = 1
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "CHASE"; boss.skillCooldown = 9999; boss.chargeCooldown = 9999
    boss.isTargetable = true; boss.phase = 1
    boss.hp = floor(boss.maxHp * 0.92)
    boss.x = p.x + 150; boss.y = p.y - 12; boss.facing = -1
    boss.titleTimer = 0
    qa.applyBoss2RigState(boss, scene)
    for i, o in ipairs(boss.orbitals or {}) do
      local ang = ((i - 1) / math.max(1, #boss.orbitals)) * (math.pi * 2) + 0.55
      o.angle = ang; o.orbitAngle = ang; o.dist = 114; o.isTargetable = true
      o.x = boss.x + math.cos(ang) * 114
      o.y = boss.y + math.sin(ang) * 114
    end
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss2_monolith_clap" then
    deps.startNewMatch("KNIGHT", { theme = "MONOLITH", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.facing = 1
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "WINDUP_CLAP"; boss.currentSkill = "SEISMIC_CLAP"
    boss.actionTimer = 18; boss.maxActionTimer = 44
    boss.isTargetable = true; boss.hasTransitionedP2 = true; boss.phase = 2; boss.isEnraged = true
    boss.enrageBarkSent = true
    boss.hp = floor(boss.maxHp * 0.45)
    boss.x = p.x + 170; boss.y = p.y - 10; boss.facing = -1
    boss.aimAngle = math.pi; boss.aimLocked = false
    boss.titleTimer = 0
    qa.applyBoss2RigState(boss, scene)
    local orb1 = bossHazards.addBossProjectile(world, {
      type = "MONOLITH_ORB", x = boss.x - 105, y = boss.y - 68, vx = -2.4, vy = 0.4,
      speed = 2.55, turnRate = 0.030, radius = 15, damage = 46, life = 180, maxLife = 210, color = "#f39c12", owner = boss
    })
    if orb1 then orb1._qaX = orb1.x; orb1._qaY = orb1.y end
    local orb2 = bossHazards.addBossProjectile(world, {
      type = "MONOLITH_ORB", x = boss.x - 95, y = boss.y + 72, vx = -2.4, vy = -0.4,
      speed = 2.55, turnRate = 0.030, radius = 15, damage = 46, life = 180, maxLife = 210, color = "#f39c12", owner = boss
    })
    if orb2 then orb2._qaX = orb2.x; orb2._qaY = orb2.y end
    world.acidPuddles[#world.acidPuddles + 1] = { x = p.x - 45, y = p.y - 78, radius = 34, life = 170, maxLife = 210, isFire = true, isEnemy = true, isMonolithLava = true, dmg = 12, tickTimer = 0 }
    world.acidPuddles[#world.acidPuddles + 1] = { x = p.x - 90, y = p.y + 84, radius = 32, life = 145, maxLife = 210, isFire = true, isEnemy = true, isMonolithLava = true, dmg = 12, tickTimer = 0 }
    for i, o in ipairs(boss.orbitals or {}) do
      local ang = ((i - 1) / math.max(1, #boss.orbitals)) * (math.pi * 2) + 0.4
      o.angle = ang; o.orbitAngle = ang; o.dist = 114; o.isTargetable = true
      o.x = boss.x + math.cos(ang) * 114
      o.y = boss.y + math.sin(ang) * 114
    end
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss2_monolith_cataclysm" then
    deps.startNewMatch("MAGE", { theme = "MONOLITH", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.facing = 1
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "CHANNELING_CATACLYSM"; boss.currentSkill = "CATACLYSM_CORE"
    boss.actionTimer = 140; boss.maxActionTimer = 210
    boss.damageTakenMult = 1.20
    boss.cataclysmAngle = 1.05; boss.cataclysmDir = 1; boss.cataclysmBeams = 2; boss.cataclysmLen = 460
    boss.cataclysmMeteorTimer = 999; boss.cataclysmSfxTimer = 999
    boss.isTargetable = true; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.isPhase3 = true; boss.phase = 3
    boss.enrageBarkSent = true; boss.phase3BarkSent = true
    boss.hp = floor(boss.maxHp * 0.18)
    boss.x = p.x + 165; boss.y = p.y - 10; boss.facing = -1
    boss.titleTimer = 0
    qa.applyBoss2RigState(boss, scene)
    boss.meltTrail = {
      { x = boss.x + 98, y = boss.y + 42, r = 24, life = 38, maxLife = 78 },
      { x = boss.x + 48, y = boss.y + 42, r = 24, life = 62, maxLife = 78 },
    }
    bossHazards.addTelegraph(world, { type = "FALLING_ROCK", x = p.x - 95, y = p.y - 55, radius = 42, timer = 22, maxTimer = 46, damage = 54, color = "#ff5e2b" })
    for i, o in ipairs(boss.orbitals or {}) do
      local ang = ((i - 1) / math.max(1, #boss.orbitals)) * (math.pi * 2) + 0.85
      o.angle = ang; o.orbitAngle = ang; o.dist = 114; o.isTargetable = true
      o.x = boss.x + math.cos(ang) * 114
      o.y = boss.y + math.sin(ang) * 114
    end
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss2_monolith_pillars" then
    deps.startNewMatch("KNIGHT", { theme = "MONOLITH", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.facing = 1
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "PROPAGATING_SURGE"; boss.actionTimer = 140; boss.maxActionTimer = 160; boss.surgeMaxTimer = 160
    boss.isTargetable = true; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.phase = 2
    boss.enrageBarkSent = true
    boss.hp = floor(boss.maxHp * 0.46)
    boss.x = p.x + 150; boss.y = p.y - 12; boss.facing = -1
    boss.titleTimer = 0
    qa.applyBoss2RigState(boss, scene)
    for _, old in ipairs(boss.orbitals or {}) do
      if old then old.dead = true; old.active = false end
    end
    boss.orbitals = {}
    for i = 1, 4 do
      local ang = ((i - 1) / 4) * (math.pi * 2) + 0.785
      local o = {
        id = (boss.id or 2000) * 100 + i, baseType = "LITOCISTO", type = "LITOCISTO",
        isBossSubTarget = true, parentBoss = boss, active = true, isTargetable = true,
        angle = ang, orbitAngle = ang, dist = 114, radius = 17, hp = 6200, maxHp = 6200,
        x = boss.x + math.cos(ang) * 114, y = boss.y + math.sin(ang) * 114,
        color = "#e67e22", hitFlash = 0, dead = false, fireTimer = 260 + i * 35, chargeGlow = (i == 1) and 0.72 or 0,
      }
      boss.orbitals[i] = o
      world.enemies[#world.enemies + 1] = o
    end
    boss.damageMitigation = 0.60
    boss.pillars = {
      { x = boss.x - 185, y = boss.y - 95, radius = 28, hp = 1800, maxHp = 1800, life = 900, maxLife = 900, riseProg = 1.0, resonateTimer = 140 },
      { x = boss.x - 110, y = boss.y + 125, radius = 28, hp = 1280, maxHp = 1800, life = 900, maxLife = 900, riseProg = 1.0, resonateTimer = 140 },
      { x = boss.x + 175, y = boss.y + 45, radius = 28, hp = 1800, maxHp = 1800, life = 900, maxLife = 900, riseProg = 1.0, resonateTimer = 0 },
    }
    boss.thermalVents = {
      { x = p.x - 120, y = p.y + 52, radius = 32, life = 900, maxLife = 900, active = true, pulsePhase = 0 },
    }
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss2_monolith_stagger" then
    deps.startNewMatch("KNIGHT", { theme = "MONOLITH", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.facing = 1
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    for _, old in ipairs(boss.orbitals or {}) do
      if old then old.dead = true; old.active = false end
    end
    boss.orbitals = {}; boss.damageMitigation = 0
    boss.actionState = "PILLAR_STAGGER"; boss.actionTimer = 140; boss.maxActionTimer = 160
    boss.damageTakenMult = 1.25
    boss.isTargetable = true; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.phase = 2
    boss.enrageBarkSent = true
    boss.hp = floor(boss.maxHp * 0.42)
    boss.x = p.x + 145; boss.y = p.y - 10; boss.facing = -1
    boss.titleTimer = 0
    qa.applyBoss2RigState(boss, scene)
    local gc = require("src.render.groundCracks")
    gc.clearGroundCraters()
    gc.addGroundCrater(boss.x - 52, boss.y + 18, 0, 72, 2, false, 0)
    for k = 0, 5 do
      local ang = k * (math.pi * 2 / 6) + 0.25
      local sx, sy = boss.x - 52 + math.cos(ang) * 58, boss.y + 12 + math.sin(ang) * 58
      world.enemyBullets[#world.enemyBullets + 1] = {
        x = sx, y = sy, _qaX = sx, _qaY = sy,
        vx = math.cos(ang) * 0.35, vy = math.sin(ang) * 0.35, angle = ang,
        radius = 6.5, dmg = 28, damage = 28, life = 300, color = "#e67e22",
        kind = "OBSIDIAN_SHARD", bulletType = "OBSIDIAN_SHARD",
        spinSpeed = (k % 2 == 0) and 0.16 or -0.16,
        isBoss = true, isBossProjectile = true, bossId = 2, owner = boss, fromPillarShard = true,
      }
    end
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss2_monolith_slags" then
    deps.startNewMatch("KNIGHT", { theme = "MONOLITH", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.facing = 1
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "CHASE"; boss.skillCooldown = 9999
    boss.isTargetable = true; boss.hasTransitionedP2 = true; boss.isEnraged = true; boss.phase = 2
    boss.slagSummonUnlocked = true; boss.slagSummonTimer = 9999
    boss.enrageBarkSent = true
    boss.hp = floor(boss.maxHp * 0.35)
    boss.x = p.x + 165; boss.y = p.y - 16; boss.facing = -1
    boss.titleTimer = 0
    qa.applyBoss2RigState(boss, scene)
    for _, old in ipairs(boss.orbitals or {}) do
      if old then old.dead = true; old.active = false end
    end
    boss.orbitals = {}
    for i = 1, 2 do
      local ang = (i == 1) and -1.85 or 1.35
      local o = {
        id = (boss.id or 2000) * 100 + i, baseType = "LITOCISTO", type = "LITOCISTO",
        isBossSubTarget = true, parentBoss = boss, active = true, isTargetable = true,
        angle = ang, orbitAngle = ang, dist = 114, radius = 17, hp = 6200, maxHp = 6200,
        x = boss.x + math.cos(ang) * 114, y = boss.y + math.sin(ang) * 114,
        color = "#e67e22", hitFlash = 0, dead = false, fireTimer = 9999, chargeGlow = 0,
      }
      boss.orbitals[i] = o
      world.enemies[#world.enemies + 1] = o
    end
    boss.damageMitigation = 0.30
    boss.pillars = {
      { x = boss.x - 190, y = boss.y - 115, radius = 28, hp = 1800, maxHp = 1800, life = 900, maxLife = 900, riseProg = 1.0, resonateTimer = 0 },
      { x = boss.x + 150, y = boss.y + 100, radius = 28, hp = 1600, maxHp = 1800, life = 900, maxLife = 900, riseProg = 1.0, resonateTimer = 0 },
    }
    world.acidPuddles = {
      { x = p.x + 48, y = p.y + 92, radius = 34, life = 300, maxLife = 300, isFire = true, isEnemy = true, isMonolithLava = true, dmg = 11, tickTimer = 0 },
    }
    local s1 = spawner.spawnEnemy(world, worldMod, "MAGMA_SLAG", boss.x - 95, boss.y - 78, { variant = 1, speedMult = 0.04, noSpeedVariance = true })
    if s1 then s1.emergeTimer = 0; s1.speed = 0.08; s1.baseSpeed = 0.08; s1.slagState = "CHASE"; s1.facing = -1; s1._qaX = s1.x; s1._qaY = s1.y end
    local s2 = spawner.spawnEnemy(world, worldMod, "MAGMA_SLAG", boss.x - 60, boss.y + 110, { variant = 2, speedMult = 0.04, noSpeedVariance = true })
    if s2 then s2.emergeTimer = 0; s2.speed = 0.08; s2.baseSpeed = 0.08; s2.slagState = "CHASE"; s2.facing = -1; s2._qaX = s2.x; s2._qaY = s2.y end
    local s3 = spawner.spawnEnemy(world, worldMod, "MAGMA_SLAG", p.x - 96, p.y - 26, { variant = 3, speedMult = 0.04, noSpeedVariance = true })
    if s3 then
      s3.emergeTimer = 0; s3.speed = 0.08; s3.baseSpeed = 0.08
      s3.slagState = "IGNITE"; s3.slagFuseMax = 165; s3.slagFuse = 138; s3.facing = 1; s3._qaX = s3.x; s3._qaY = s3.y
    end
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif BOSS3_INTRO_SCENES[scene] then
    local cfg = BOSS3_INTRO_SCENES[scene]
    local introMod = require("src.render.bosses.supremeReaperIntro")
    deps.startNewMatch("ROGUE", { theme = "REAPER", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.vx = 0; p.vy = 0; p.facing = 1
    world.props = {}
    world.gems = {}
    local boss = spawner.spawnBoss(world, p, 3, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 3
    applyBoss3IntroQaState(boss, cfg, p)
    local fZoom, fX, fY = introMod.getIntroFraming(boss, cam.baseZoom, cam.viewW, cam.viewH, p)
    cam.cinematic.isCinematic = true
    cam.cinematic.returningToPlayer = false
    cam.cinematic.lastCinematicBossId = 3
    cam.cinematic.letterboxProgress = 1.0
    cam.cinematic.bossZoom = fZoom; cam.cinematic.panX = fX; cam.cinematic.panY = fY
    cam.setZoom(fZoom); cam.followTarget(fX, fY)
    barks.clear(world)
    world.waveAnnouncement = nil
    world.lastAnnouncedWaveIndex = world.waveLevel or 1
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss4_intro" then
    local introMod = require("src.render.bosses.abyssSovereignIntroDeath")
    deps.startNewMatch("MAGE", { theme = "ABYSS", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x = 185; p.y = 140; p.vx = 0; p.vy = 0; p.facing = -1
    local boss = spawner.spawnBoss(world, p, 4, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 5
    boss.x = 0; boss.y = 0; boss.arenaCenterX = 0; boss.arenaCenterY = 0
    boss.arenaRadius = 620; boss.targetArenaRadius = 620
    world.arenaBounds = { type = "circle", cx = 0, cy = 0, radius = 620 }
    abyssArena.setState(0, 0, 620, 1)
    boss.actionState = "SPAWN_INTRO"
    boss.introDuration = 560
    boss.introTimer = 560 * (1 - 0.72)
    boss.introAnimFrame = 45
    boss.isTargetable = false
    boss.titleTimer = 115; boss.titleMaxTimer = 210; boss.hasTriggeredTitle = true
    boss.sfx1 = true; boss.sfx2 = true
    local fZoom, fYNorm = introMod.getIntroFraming(cam.viewW, cam.viewH, boss.radius or 52, cam.baseZoom, 0.72)
    local fX, fY = boss.x, boss.y + (cam.viewH / fZoom) * (0.5 - fYNorm)
    cam.cinematic.isCinematic = true
    cam.cinematic.returningToPlayer = false
    cam.cinematic.letterboxProgress = 1.0
    cam.cinematic.bossZoom = fZoom; cam.cinematic.panX = fX; cam.cinematic.panY = fY
    cam.setZoom(fZoom); cam.followTarget(fX, fY)
    barks.clear(world)
    world.waveAnnouncement = nil
    world.lastAnnouncedWaveIndex = world.waveLevel or 1
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif BOSS3_DEATH_SCENES[scene] then
    local cfg = BOSS3_DEATH_SCENES[scene]
    deps.startNewMatch("ROGUE", { theme = "REAPER", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.x = -120; p.y = 20; p.vx = 0; p.vy = 0; p.facing = 1; p.iFrames = 999999
    world.props = {}; world.gems = {}
    local boss = spawner.spawnBoss(world, p, 3, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 3
    boss.x = 60; boss.y = -10; boss.facing = 1
    boss.diedOnThrone = true; boss.isThronePhase = true
    boss.throneX = boss.x; boss.throneY = boss.y
    boss.hp = 0
    boss.actionState = "DEATH_COLLAPSE"
    boss.deathMaxTimer = 360
    boss.deathTimer = 360 * (1 - cfg.progress)
    boss.deathProgress = cfg.progress
    boss.defeatProgress = cfg.progress
    boss.deathSeed = 1337
    boss.deathLanternAngles = { 0.2, 2.3, 4.4 }
    boss.lanterns = {}
    boss.walkPhase = 0; boss.moveSpeedNorm = 0; boss.jawDrop = 0; boss.jawTarget = 0; boss.scytheAngle = 0
    boss.isEnraged = true; boss.isPhase3 = true
    boss.isTargetable = false; boss.isVulnerable = false; boss.titleTimer = 0
    local isPortrait = cam.viewH > cam.viewW
    local zMult = isPortrait and 0.84 or 0.88
    if cfg.progress >= 0.25 and cfg.progress < 0.82 then zMult = isPortrait and 0.74 or 0.78 end
    cam.cinematic.isCinematic = true; cam.cinematic.returningToPlayer = false; cam.cinematic.letterboxProgress = 1.0
    cam.cinematic.bossZoom = cam.baseZoom * zMult; cam.cinematic.panX = boss.x; cam.cinematic.panY = boss.y - 16
    cam.setZoom(cam.cinematic.bossZoom); cam.followTarget(boss.x, boss.y - 16)
    barks.clear(world); world.waveAnnouncement = nil; world.grid:rebuild(world.enemies)
    return true

  elseif scene == "v1_boss3_reaper_p1" or scene == "v1_boss3_reaper_p2" or scene == "v1_boss3_reaper_vuln"
    or scene == "v1_boss3_walk_p1_contact" or scene == "v1_boss3_walk_p1_passing"
    or scene == "v1_boss3_walk_p2_stride" or scene == "v1_boss3_walk_p3_dual" then
    deps.startNewMatch("ROGUE", { theme = "REAPER", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.evolvedSword = true; p.orbitals = 2
    world.props = {}; world.gems = {}
    local boss = spawner.spawnBoss(world, p, 3, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 3
    boss.isTargetable = true; boss.titleTimer = 0
    local isPortrait = love.graphics.getHeight() > love.graphics.getWidth()
    boss.x = isPortrait and (p.x + 16) or (p.x + 225)
    boss.y = isPortrait and (p.y - 160) or (p.y - 8)
    boss.facing = -1
    boss.enrageBarkSent = true; boss.phase3BarkSent = true
    boss.scytheAngle = 0; boss.scytheTargetAngle = 0; boss.prevScytheAngle = 0
    boss.crankAngle = 0; boss.wingFlap = 0; boss.floatBob = 0; boss.walkPhase = 0; boss.moveSpeedNorm = 0; boss.tilt = 0; boss.tiltTarget = 0
    local isWalk = (scene == "v1_boss3_walk_p1_contact" or scene == "v1_boss3_walk_p1_passing"
      or scene == "v1_boss3_walk_p2_stride" or scene == "v1_boss3_walk_p3_dual")
    local isP2 = (scene == "v1_boss3_reaper_p2" or scene == "v1_boss3_walk_p2_stride" or scene == "v1_boss3_walk_p3_dual")
    local isP3 = (scene == "v1_boss3_walk_p3_dual")
    local isVuln = (scene == "v1_boss3_reaper_vuln")
    boss.isEnraged = isP2; boss.hasEnraged = isP2
    boss.isPhase3 = isP3; boss.hasDualScythes = isP3
    boss.isVulnerable = isVuln
    boss.actionState = isVuln and "RECOVERY" or (isWalk and "CHASE" or "IDLE")
    boss.recoveryTimer = isVuln and 120 or 0
    boss.collapseProgress = isVuln and 0.85 or 0
    boss.wingSpan = isVuln and 0.38 or (isP3 and 1.05 or (isP2 and 1.00 or 0.90))
    boss.wingTargetSpan = boss.wingSpan
    boss.hp = floor(boss.maxHp * (isP3 and 0.16 or (isP2 and 0.36 or (isVuln and 0.62 or 0.85))))
    boss.jawDrop = isVuln and 0.14 or 0; boss.jawTarget = boss.jawDrop
    if isWalk then
      boss.moveSpeedNorm = 1.0
      boss.walkFwdNorm = 1.0
      boss.walkVertNorm = 0.0
      boss.clothWavePhase = 0.42
      if scene == "v1_boss3_walk_p1_contact" then
        boss.facing = -1; boss.walkPhase = 0.12
      elseif scene == "v1_boss3_walk_p1_passing" then
        boss.facing = 1; boss.walkPhase = 1.95
        boss.x = isPortrait and (p.x - 16) or (p.x - 210)
      elseif scene == "v1_boss3_walk_p2_stride" then
        boss.facing = -1; boss.walkPhase = 3.25
      elseif scene == "v1_boss3_walk_p3_dual" then
        boss.facing = -1; boss.walkPhase = 4.95
      end
    end
    local lCount = isP2 and 4 or 3
    if isVuln then
      boss.lanterns = {}
    else
      boss.lanterns = {}
      for i = 1, lCount do
        local ang = 0.35 + ((i - 1) / lCount) * (math.pi * 2)
        local lo = {
          id = 3900 + i, baseType = "LANTERNA", type = "LANTERNA",
          isBossSubTarget = true, parentBoss = boss, active = true, isTargetable = true,
          orbitAngle = ang, angle = ang, dist = 168, sway = 0, flickerPhase = i * 2.1,
          x = boss.x + math.cos(ang) * 168,
          y = boss.y + 34 + math.sin(ang) * 168 * 0.42,
          radius = 16, hp = 3200 - i * 350, maxHp = 4000, dead = false, orbitalHitCd = 99,
        }
        boss.lanterns[i] = lo
        world.enemies[#world.enemies + 1] = lo
      end
    end
    boss.orbitalHitCd = 99
    barks.clear(world); world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif BOSS3_ATTACK_SCENES[scene] then
    deps.startNewMatch("ROGUE", { theme = "REAPER", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.evolvedSword = true; p.orbitals = 0
    world.props = {}; world.gems = {}
    local boss = spawner.spawnBoss(world, p, 3, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 3
    applyBoss3AttackQaState(scene, world, boss, p, bossHazards)
    barks.clear(world); world.waveAnnouncement = nil; world.grid:rebuild(world.enemies)
    p.iFrames = 999999; p.bossIFrames = 999999
    return true

  elseif BOSS3_THRONE_SCENES[scene] then
    deps.startNewMatch("ROGUE", { theme = "REAPER", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.evolvedSword = true; p.orbitals = 0; p.vx = 0; p.vy = 0; p.facing = 1
    world.props = {}; world.gems = {}
    local boss = spawner.spawnBoss(world, p, 3, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 3
    applyBoss3ThroneQaState(scene, world, boss, p, bossHazards)
    if scene == "v1_boss3_p3_throne_reassemble" then
      local isPortrait = cam.viewH > cam.viewW
      cam.cinematic.isCinematic = true; cam.cinematic.returningToPlayer = false; cam.cinematic.letterboxProgress = 1.0
      cam.cinematic.bossZoom = cam.baseZoom * (isPortrait and 0.85 or 0.92)
      cam.cinematic.panX = boss.x; cam.cinematic.panY = boss.y - 12
      cam.setZoom(cam.cinematic.bossZoom); cam.followTarget(boss.x, boss.y - 12)
    end
    barks.clear(world); world.waveAnnouncement = nil; world.grid:rebuild(world.enemies)
    p.iFrames = 999999; p.bossIFrames = 999999
    return true

  elseif scene == "v1_bestiary_thanatos" then
    progression.resetInMemory()
    progression.recordCreatureKill("BOSS_1")
    progression.recordCreatureKill("BOSS_2")
    progression.recordCreatureKill("BOSS_3")
    progression.markAllBestiarySeen()
    bestiaryScreen.setCategory("BOSS")
    bestiaryScreen.open("BOSS_3")
    bestiaryScreen.setDeterministicTime(1.2)
    deps.setUiScreen("BESTIARY")
    return true

  elseif scene == "v1_boss3_reaper" then
    deps.startNewMatch("ROGUE", { theme = "REAPER", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.evolvedSword = true; p.orbitals = 3
    world.props = {}
    world.gems = {}
    local boss = spawner.spawnBoss(world, p, 3, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 3
    boss.actionState = "DEATH_TOLL_ACTIVE"; boss.isTargetable = true
    boss.hasEnraged = true; boss.isEnraged = true; boss.isPhase3 = true; boss.hasDualScythes = true
    boss.enrageBarkSent = true; boss.phase3BarkSent = true
    boss.hp = floor(boss.maxHp * 0.16)
    local isPortrait = love.graphics.getHeight() > love.graphics.getWidth()
    boss.x = isPortrait and (p.x + 16) or (p.x + 225)
    boss.y = isPortrait and (p.y - 160) or (p.y - 8)
    boss.facing = -1
    boss.titleTimer = 0
    boss.scytheAngle = 0; boss.scytheTargetAngle = 0; boss.prevScytheAngle = 0
    boss.wingSpan = 1.05; boss.wingTargetSpan = 1.05; boss.wingFlap = 0
    boss.floatBob = 0; boss.walkPhase = 0; boss.moveSpeedNorm = 0; boss.jawDrop = 0; boss.jawTarget = 0; boss.tilt = 0; boss.tiltTarget = 0
    for i, l in ipairs(boss.lanterns or {}) do
      local ang = 0.35 + ((i - 1) / math.max(1, #boss.lanterns)) * (math.pi * 2)
      l.orbitAngle = ang; l.angle = ang; l.dist = 168; l.sway = 0
      l.x = boss.x + math.cos(ang) * 168
      l.y = boss.y + 34 + math.sin(ang) * 168 * 0.42
      l.isTargetable = true; l.active = true; l.orbitalHitCd = 99
    end
    boss.orbitalHitCd = 99
    boss.deathToll = { chimesLeft = 1, nextChimeTimer = 40, rings = { { x = boss.x, y = boss.y, r = 165, maxR = 680, safeOffset = 0.6 } } }
    boss.soulWells = { { x = p.x - 90, y = p.y + 65, radius = 44, fuse = 25, maxFuse = 44, detonated = false } }
    bossHazards.addBossProjectile(world, { type = "SOUL_SCYTHE", x = p.x - 60, y = p.y - 90, vx = 3.5, vy = 2.0, radius = 20, damage = 55, life = 90, maxLife = 140, angle = 0.8 })
    barks.clear(world)
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss4_sovereign" then
    deps.startNewMatch("MAGE", { theme = "ABYSS", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    local b4Mod = require("src.entities.bosses.abyssSovereign")
    p.evolvedStaff = true; p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 4, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 4
    boss.x = 0; boss.y = 0; boss.arenaCenterX = 0; boss.arenaCenterY = 0
    boss.arenaRadius = 520; boss.targetArenaRadius = 520; boss.phase = 2; boss.hasTriggeredPhase2 = true; boss.isEnraged = true
    boss.enrageBarkSent = true
    boss.hp = floor(boss.maxHp * 0.54)
    world.arenaBounds = { type = "circle", cx = 0, cy = 0, radius = 520 }
    abyssArena.setState(0, 0, 520, 2)
    p.x = 185; p.y = 110; p.vx = 0; p.vy = 0
    boss.actionState = "CASTING"; boss.currentSkill = "VOID_CRUCIFIX"; boss.stateTimer = 110; boss.castMax = 145
    boss.beamAngle = 0; boss.beamDir = 1; boss.crucifixAngle = 0; boss.inversionFlashTimer = 0
    boss.isTargetable = true; boss.titleTimer = 0; boss.eyeAperture = 1.0; boss.idleBlend = 0.0; boss.tentacleExtension = 1.0
    -- HTML5 init.js starts with anchors = []; clear spawned anchors in parity snapshot
    if boss.anchors then
      for i = #world.enemies, 1, -1 do
        if world.enemies[i].isBossSubTarget then table.remove(world.enemies, i) end
      end
      boss.anchors = {}
    end
    boss.activeAnchorsCount = 0; boss.damageMitigation = 0
    b4Mod.beginArenaPattern(boss, p, "ECLIPSE_SECTORS")
    boss.currentSkill = "VOID_CRUCIFIX"
    boss.healingZones = { { x = -140, y = 140, radius = 73, life = 320, maxLife = 420, pulseTimer = 24, tickAcc = 0, playerInside = false } }
    if deps.barks and deps.barks.clear then deps.barks.clear(world) end
    world.grid:rebuild(world.enemies)
    p.iFrames = 999999
    return true

  elseif scene == "v1_boss4_death" then
    deps.startNewMatch("KNIGHT", { theme = "ABYSS", sandboxMode = true, noInitialWave = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.evolvedHammer = true; p.x = 120; p.y = 85; p.vx = 0; p.vy = 0
    local boss = spawner.spawnBoss(world, p, 4, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 4
    boss.x = 0; boss.y = 0; boss.arenaCenterX = 0; boss.arenaCenterY = 0
    boss.arenaRadius = 560; boss.targetArenaRadius = 560
    boss.phase = 3; boss.hp = 0; boss.actionState = "DEATH_COLLAPSE"
    boss.isEnraged = true; boss.enrageBarkSent = true
    boss.defeatMaxTimer = 540; boss.defeatTimer = 210; boss.defeatProgress = 1 - 210 / 540
    boss.victoryBlastDone = true; boss.damageMitigation = 0; boss.titleTimer = 0
    if boss.anchors then
      for i = #world.enemies, 1, -1 do
        if world.enemies[i].isBossSubTarget then table.remove(world.enemies, i) end
      end
      boss.anchors = {}
    end
    boss.activeAnchorsCount = 0; boss.healingZones = {}; boss.arenaPattern = nil
    world.bossShockwaves = {}
    if deps.barks and deps.barks.clear then deps.barks.clear(world) end
    world.arenaBounds = { type = "circle", cx = 0, cy = 0, radius = 560 }
    abyssArena.setState(0, 0, 560, 3)
    p.iFrames = 999999
    return true

  -- Modals & Death Scenarios
  elseif scene == "v1_modal_levelup_desktop" or scene == "v1_modal_levelup_mobile" then
    local isMob = (scene == "v1_modal_levelup_mobile")
    deps.startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = false, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 5; p.rerolls = 2; p.auraLvl = 2
    for i = 1, 24 do
      local ang = (i / 24) * TAU
      spawner.spawnEnemy(world, worldMod, "ZOMBIE", p.x + cos(ang) * 200, p.y + sin(ang) * 200)
    end
    world.grid:rebuild(world.enemies)
    world.pendingLevelUps = 2
    world.isLevelUpOpen = true
    local upg = worldMod.UPGRADES
    local ids = isMob and { "crit", "hammer_impact", "dmg" } or { "dmg", "armor", "frost_passive" }
    local picked = {}
    for _, wantId in ipairs(ids) do
      for _, c in ipairs(upg.upgrades or {}) do
        if c.id == wantId then picked[#picked + 1] = c; break end
      end
    end
    world.levelUpChoices = picked
    if levelUpModal and levelUpModal.setDeterministicTime then
      levelUpModal.setDeterministicTime(2.0)
    end
    return true

  elseif scene == "v1_modal_chest" then
    deps.startNewMatch("ROGUE", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    playerMod.applyUpgradeEffect("sword_extra", p)
    playerMod.applyUpgradeEffect("sword_extra", p)
    playerMod.applyUpgradeEffect("sword_extra", p)
    playerMod.applyUpgradeEffect("wings", p)
    p.evolvedSword = false
    chestModal.open(world, p, playerMod, "BOSS", nil, cam, progression, nil, worldMod, {
      skipStats = true,
      deterministicRewards = {
        {
          id = "evolved_sword",
          iconKey = "evolved_sword",
          title = "Lâmina Dimensional",
          badge = "Evolução Suprema",
          subLabel = "PODER MÁXIMO • TRANSCENDÊNCIA",
          desc = "Fusão: Lâminas Espirituais + Asas do Vento! Dispara espadas espaciais gigantes com perfuração quádrupla.",
          isLegendary = true,
          isEvolution = true,
        },
        {
          id = "orbitals",
          iconKey = "orbitals",
          title = "Bíblias Protetoras",
          badge = "Bíblias",
          deltaLines = { "Bíblias: 1 → 2" },
          desc = "Bíblias giram ao seu redor, causando dano e empurrando inimigos.",
          isLegendary = false,
          hasLiveDelta = true,
        },
        {
          id = "armor",
          iconKey = "armor",
          title = "Armadura Rúnica",
          badge = "Passiva",
          deltaLines = { "Vida máxima: 65 → 95", "Vida atual: 65 → 95" },
          desc = "Aumenta sua vida máxima e sua vida atual.",
          isLegendary = false,
          hasLiveDelta = true,
        },
      }
    })
    chestModal.setDeterministicTime(world, 1.4, 3, false, true)
    return true

  elseif scene == "v1_dropped_chests_all_tiers" then
    deps.startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    world.enemies = {}
    world.props = {}
    world.gems = {}
    world.drops = {}
    pickups.spawnChest(world, p.x - 95, p.y - 50, false, "MINI_BOSS", { isResting = true })
    pickups.spawnChest(world, p.x,      p.y - 50, true,  "BOSS", { isResting = true })
    pickups.spawnChest(world, p.x + 95, p.y - 50, true,  "LEGENDARY_ALTAR", { isResting = true })
    world.seconds = 120; world.hordeSeconds = 120; world.waveLevel = 3; world.kills = 80
    p.iFrames = 999999
    return true

  elseif scene == "v1_modal_chest_miniboss" then
    deps.startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    chestModal.open(world, p, playerMod, "MINI_BOSS", nil, cam, progression, nil, worldMod, {
      skipStats = true,
      deterministicRewards = {
        {
          id = "dmg",
          iconKey = "dmg",
          title = "Lâmina Afiada",
          badge = "Passiva",
          deltaLines = { "Dano base: 18 → 23" },
          desc = "Aumenta o dano de todas as suas armas e projéteis.",
          isLegendary = false,
          hasLiveDelta = true,
        },
        {
          id = "wings",
          iconKey = "wings",
          title = "Asas do Vento",
          badge = "Passiva",
          deltaLines = { "Velocidade: 100% → 112%" },
          desc = "Aumenta sua velocidade de movimento na arena.",
          isLegendary = false,
          hasLiveDelta = true,
        },
      }
    })
    chestModal.setDeterministicTime(world, 1.6, 2, true, false)
    return true

  elseif scene == "v1_modal_chest_altar" then
    deps.startNewMatch("MAGE", { theme = "VAMPIRE", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    chestModal.open(world, p, playerMod, "LEGENDARY_ALTAR", nil, cam, progression, nil, worldMod, {
      skipStats = true,
      deterministicRewards = {
        {
          id = "evolved_staff",
          iconKey = "evolved_staff",
          title = "Cajado Astral",
          badge = "Evolução Suprema",
          subLabel = "PODER MÁXIMO • TRANSCENDÊNCIA",
          desc = "Fusão lendária que invoca rajadas arcanas guiadas em cadeia.",
          isLegendary = true,
          isEvolution = true,
        },
        {
          id = "crit",
          iconKey = "crit",
          title = "Olho Carmesim",
          badge = "Passiva",
          deltaLines = { "Chance crítica: 10% → 18%" },
          desc = "Aumenta a chance de golpes críticos devastadores.",
          isLegendary = false,
          hasLiveDelta = true,
        },
        {
          id = "blood_tribute",
          iconKey = "blood_tribute",
          title = "Tributo do Sangue Ancestral",
          badge = "Dádiva de Sangue",
          deltaLines = { "Vida Total & +40 Ouro" },
          desc = "O altar consagra sua vitória: restaura sua vida ao máximo e concede almas persistentes.",
          isLegendary = true,
          hasLiveDelta = true,
        },
      }
    })
    chestModal.setDeterministicTime(world, 1.6, 3, true, false)
    return true

  elseif scene == "v1_modal_chest_mobile" then
    deps.startNewMatch("ROGUE", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    chestModal.open(world, p, playerMod, "BOSS", nil, cam, progression, nil, worldMod, {
      skipStats = true,
      deterministicRewards = {
        {
          id = "evolved_sword",
          iconKey = "evolved_sword",
          title = "Lâmina Dimensional",
          badge = "Evolução Suprema",
          subLabel = "PODER MÁXIMO • TRANSCENDÊNCIA",
          desc = "Fusão: Lâminas Espirituais + Asas do Vento! Dispara espadas espaciais gigantes com perfuração quádrupla.",
          isLegendary = true,
          isEvolution = true,
        },
        {
          id = "orbitals",
          iconKey = "orbitals",
          title = "Bíblias Protetoras",
          badge = "Bíblias",
          deltaLines = { "Bíblias: 1 → 2" },
          desc = "Bíblias giram ao seu redor, causando dano e empurrando inimigos.",
          isLegendary = false,
          hasLiveDelta = true,
        },
        {
          id = "armor",
          iconKey = "armor",
          title = "Armadura Rúnica",
          badge = "Passiva",
          deltaLines = { "Vida máxima: 65 → 95", "Vida atual: 65 → 95" },
          desc = "Aumenta sua vida máxima e sua vida atual.",
          isLegendary = false,
          hasLiveDelta = true,
        },
      }
    })
    chestModal.setDeterministicTime(world, 1.6, 3, true, false)
    return true

  elseif scene == "v1_modal_pause_desktop" then
    deps.startNewMatch("KNIGHT", { theme = "DESERT", sandboxMode = false, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 9; p.auraLvl = 4; p.orbitals = 2
    playerMod.applyUpgradeEffect("hammer_crush", p)
    playerMod.applyUpgradeEffect("hammer_crush", p)
    playerMod.applyUpgradeEffect("dmg", p)
    playerMod.applyUpgradeEffect("armor", p)
    playerMod.applyUpgradeEffect("wings", p)
    playerMod.applyUpgradeEffect("crit", p)
    world.seconds = 214; world.waveLevel = 7; world.kills = 482
    pauseModal.open(world, nil)
    if pauseModal.setDeterministicTime then pauseModal.setDeterministicTime(2.0) end
    return true

  elseif scene == "v1_modal_pause_settings_desktop" then
    deps.startNewMatch("KNIGHT", { theme = "DESERT", sandboxMode = false, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 9; p.auraLvl = 4; p.orbitals = 2
    world.seconds = 214; world.waveLevel = 7; world.kills = 482
    pauseModal.open(world, nil)
    pauseModal.setTab("settings")
    if pauseModal.setDeterministicTime then pauseModal.setDeterministicTime(2.0) end
    return true

  elseif scene == "v1_home_settings_desktop" or scene == "v1_home_settings_mobile" then
    progression.resetInMemory()
    progression.recordRunProgress({ bossDefeated = 1 }, nil)
    for _ = 1, 5 do progression.recordCreatureKill("ZOMBIE") end
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    progression.setGold(1250)
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("KNIGHT", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("idle", { noAudio = true, silent = true })
    charSelectScreen.setDeterministicStageTime(1.2, 0)
    deps.setUiScreen("CHAR_SELECT")
    pauseModal.openHomeSettings({ noAudio = true })
    if pauseModal.setDeterministicTime then pauseModal.setDeterministicTime(2.0) end
    return true

  elseif scene == "v1_modal_pause_mobile" then
    deps.startNewMatch("ROGUE", { theme = "DESERT", sandboxMode = false, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 7; world.seconds = 145; world.waveLevel = 5; world.kills = 260
    pauseModal.open(world, nil)
    pauseModal.setTab("settings")
    if pauseModal.setDeterministicTime then pauseModal.setDeterministicTime(2.0) end
    return true

  elseif scene == "v1_hero_death_cinematic" then
    deps.startNewMatch("KNIGHT", { theme = "VAMPIRE", sandboxMode = false, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 8
    for i = 1, 14 do
      local a = (i / 14) * TAU
      local r = (i <= 8) and (78 + (i % 3) * 14) or (122 + (i % 2) * 16)
      spawner.spawnEnemy(world, worldMod, i % 4 == 0 and "BAT" or "ZOMBIE", cos(a) * r, sin(a) * r * 0.78)
    end
    world.grid:rebuild(world.enemies)
    deathAnimation.start(world, p, cam, nil)
    for _ = 1, 165 do
      deathAnimation.update(world, p, cam, 1.0, nil)
    end
    return true

  elseif scene == "v1_hero_death_disperse" then
    deps.startNewMatch("KNIGHT", { theme = "VAMPIRE", sandboxMode = false, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 8
    for i = 1, 14 do
      local a = (i / 14) * TAU
      local r = (i <= 8) and (78 + (i % 3) * 14) or (122 + (i % 2) * 16)
      spawner.spawnEnemy(world, worldMod, i % 4 == 0 and "BAT" or "ZOMBIE", cos(a) * r, sin(a) * r * 0.78)
    end
    world.grid:rebuild(world.enemies)
    deathAnimation.start(world, p, cam, nil)
    for _ = 1, 320 do
      deathAnimation.update(world, p, cam, 1.0, nil)
    end
    return true

  elseif scene == "v1_hero_death_skeleton" then
    deps.startNewMatch("KNIGHT", { theme = "VAMPIRE", sandboxMode = false, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 8
    for i = 1, 12 do
      local a = (i / 12) * TAU
      spawner.spawnEnemy(world, worldMod, i % 3 == 0 and "BAT" or "ZOMBIE", cos(a) * 115, sin(a) * 90)
    end
    world.grid:rebuild(world.enemies)
    deathAnimation.start(world, p, cam, nil)
    for _ = 1, 408 do
      deathAnimation.update(world, p, cam, 1.0, nil)
    end
    return true

  elseif scene == "v1_modal_gameover" then
    progression.resetInMemory()
    deps.startNewMatch("MAGE", { theme = "VAMPIRE", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 11; world.seconds = 285; world.waveLevel = 8; world.kills = 717; world.goldEarned = 236
    playerMod.applyUpgradeEffect("dmg", p)
    p.hp = 0
    world.killerInfo = { id = "BOSS_1", name = "Lorde Vampírico", category = "BOSS", attackSource = "FOICE CARMESIM", damage = 68, pctHp = 92, color = "#8e44ad" }
    world.isGameOver = true
    deps.finalizeRunEnd(false)
    if gameOverModal then
      if gameOverModal.setVerdictIndex then gameOverModal.setVerdictIndex(66) end
      if gameOverModal.setDeterministicTime then gameOverModal.setDeterministicTime(3.30) end
    end
    return true

  elseif scene == "v1_modal_gameover_apophis" then
    progression.resetInMemory()
    deps.startNewMatch("KNIGHT", { theme = "SANDWORM", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 13; world.seconds = 248; world.waveLevel = 4; world.kills = 584; world.goldEarned = 310
    playerMod.applyUpgradeEffect("hammer_crush", p)
    playerMod.applyUpgradeEffect("armor", p)
    p.hp = 0
    world.killerInfo = { id = "BOSS_5", name = "Apófis, o Devorador das Dunas", category = "BOSS", attackSource = "AREIA MOVEDIÇA", damage = 68, pctHp = 88, color = "#d4a656" }
    world.isGameOver = true
    deps.finalizeRunEnd(false)
    if gameOverModal then
      if gameOverModal.setVerdictIndex then gameOverModal.setVerdictIndex(42) end
      if gameOverModal.setDeterministicTime then gameOverModal.setDeterministicTime(3.48) end
    end
    return true

  elseif scene == "v1_gameplay_kragdor_draw" then
    deps.startNewMatch("BARBARIAN", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true, noMeta = true, playAxeDraw = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 1; world.seconds = 1; world.waveLevel = 1; world.kills = 0
    p.hp = p.maxHp
    p.facing = 1
    p.axeDrawMax = 58
    p.axeDrawTimer = math.floor(58 * (1 - 0.45))
    p.axeAngle = 0
    for i = 1, 6 do
      local a = (i / 6) * TAU + 0.35
      local dist = 135 + (i % 2) * 45
      spawner.spawnEnemy(world, worldMod, "ZOMBIE", cos(a) * dist, sin(a) * dist)
    end
    world.grid:rebuild(world.enemies)
    return true

  elseif scene == "v1_gameplay_kael_ult" then
    deps.startNewMatch("ROGUE", { theme = "DESERT", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 6; world.seconds = 48; world.waveLevel = 3; world.kills = 140
    p.hp = p.maxHp
    -- Spawn a dense ring of zombies, exploder, shooter, stalker, and minibosses around Kael
    for i = 1, 14 do
      local a = (i / 14) * TAU
      spawner.spawnEnemy(world, worldMod, "ZOMBIE", cos(a) * (48 + (i % 3) * 38), sin(a) * (48 + (i % 3) * 38))
    end
    spawner.spawnEnemy(world, worldMod, "EXPLODER", 45, 25)
    spawner.spawnEnemy(world, worldMod, "SHOOTER", 130, -40)
    spawner.spawnEnemy(world, worldMod, "SNIPER_CULTIST", -155, -25)
    spawner.spawnEnemy(world, worldMod, "PHALANX_LEADER", -72, 30)
    spawner.spawnEnemy(world, worldMod, "ZOMBIE_ALPHA", 82, 55)
    world.grid:rebuild(world.enemies)
    return true

  elseif scene == "v1_gameplay_ignis_ult_active" then
    local ignisUlt = require("src.render.ignisUlt")
    deps.startNewMatch("MAGE", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 7; p.hp = p.maxHp; p.iFrames = 999999; p.x = -150; p.y = 30; p.facing = 1
    p.vx = 0; p.vy = 0; p.skillCd = 360
    world.seconds = 62; world.waveLevel = 4; world.kills = 195
    local ang = -0.18
    local ca, sa = cos(ang), sin(ang)
    local types = { "ZOMBIE", "GOLEM", "SHIELDED", "BAT", "ZOMBIE", "GOLEM", "ZOMBIE", "BAT", "SHIELDED", "ZOMBIE" }
    for i = 1, #types do
      local dist = 115 + (i - 1) * 38
      local off = ((i % 2 == 0) and 1 or -1) * (10 + (i % 3) * 14)
      local ex = p.x + ca * dist - sa * off
      local ey = p.y + sa * dist + ca * off
      local mob = spawner.spawnEnemy(world, worldMod, types[i], ex, ey)
      if mob and i <= 6 then mob.fireBurnTimer = 140 end
    end
    world.grid:rebuild(world.enemies)
    p.ignisBeamAngle = ang
    p.ignisBeamMax = ignisUlt.CFG.totalDuration
    p.ignisBeamTimer = ignisUlt.CFG.totalDuration - 52
    p.ignisBeamScorchActive = true
    ignisUlt.clearIgnisStepEffects()
    local bx0 = p.x + ca * 16
    local by0 = p.y - 16 + sa * 12
    ignisUlt.beginBeamScorch(bx0, by0, ang, ignisUlt.CFG.beamLength, ignisUlt.CFG.beamHalfWidth, false)
    ignisUlt.updateIgnisStepEffects(36)
    if deps.cam then deps.cam.followTarget(p.x + 120, p.y - 20) end
    return true

  elseif scene == "v1_gameplay_ignis_ult_scorch_hot" then
    local ignisUlt = require("src.render.ignisUlt")
    deps.startNewMatch("MAGE", { theme = "DESERT", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 8; p.hp = p.maxHp; p.iFrames = 999999; p.x = -140; p.y = 45; p.facing = 1
    p.vx = 0; p.vy = 0; p.skillCd = 290
    world.seconds = 84; world.waveLevel = 4; world.kills = 260
    local ang = -0.30
    local bx0 = p.x + cos(ang) * 16
    local by0 = p.y - 16 + sin(ang) * 12
    ignisUlt.clearIgnisStepEffects()
    ignisUlt.beginBeamScorch(bx0, by0, ang, ignisUlt.CFG.beamLength, ignisUlt.CFG.beamHalfWidth, false)
    ignisUlt.updateIgnisStepEffects(80)
    ignisUlt.endBeamScorch()
    ignisUlt.updateIgnisStepEffects(16)
    p.x = -155; p.y = 58
    if deps.cam then deps.cam.followTarget(40, -10) end
    return true

  elseif scene == "v1_gameplay_ignis_ult_scorch_cool" then
    local ignisUlt = require("src.render.ignisUlt")
    deps.startNewMatch("MAGE", { theme = "ASHLANDS", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 12; p.hp = p.maxHp; p.iFrames = 999999; p.evolvedStaff = true; p.x = -130; p.y = 55; p.facing = 1
    p.vx = 0; p.vy = 0; p.skillCd = 160
    world.seconds = 190; world.waveLevel = 7; world.kills = 640
    local ang = -0.24
    local bx0 = p.x + cos(ang) * 16
    local by0 = p.y - 16 + sin(ang) * 12
    ignisUlt.clearIgnisStepEffects()
    ignisUlt.beginBeamScorch(bx0, by0, ang, ignisUlt.CFG.beamLength, ignisUlt.CFG.beamHalfWidth, true)
    ignisUlt.updateIgnisStepEffects(20)
    for k = 1, 4 do
      ignisUlt.updateBeamScorch(bx0 + k * 18, by0 - k * 16, ignisUlt.CFG.beamLength)
      ignisUlt.updateIgnisStepEffects(12)
    end
    ignisUlt.endBeamScorch()
    ignisUlt.updateIgnisStepEffects(145)
    if deps.cam then deps.cam.followTarget(60, -10) end
    return true

  elseif scene == "v1_gameplay_ignis_ult_strafe_active" then
    local ignisUlt = require("src.render.ignisUlt")
    deps.startNewMatch("MAGE", { theme = "DESERT", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 9; p.hp = p.maxHp; p.iFrames = 999999; p.x = -90; p.y = 40; p.facing = 1
    p.vx = 0; p.vy = 0; p.skillCd = 340
    local ang = -0.35
    local ca, sa = cos(ang), sin(ang)
    for i = 1, 8 do
      local dist = 95 + (i - 1) * 44
      local off = ((i % 2 == 0) and 1 or -1) * 16
      spawner.spawnEnemy(world, worldMod, (i % 3 == 0) and "GOLEM" or "ZOMBIE", p.x + ca * dist - sa * off, p.y + sa * dist + ca * off)
    end
    world.grid:rebuild(world.enemies)
    local startX = p.x - 42
    local startY = p.y + 34
    ignisUlt.clearIgnisStepEffects()
    ignisUlt.beginBeamScorch(startX + ca * 16, startY - 16 + sa * 12, ang, ignisUlt.CFG.beamLength, ignisUlt.CFG.beamHalfWidth, false)
    for k = 1, 3 do
      local sx = startX + k * 14
      local sy = startY - k * 11.33
      ignisUlt.updateBeamScorch(sx + ca * 16, sy - 16 + sa * 12, ignisUlt.CFG.beamLength)
      ignisUlt.updateIgnisStepEffects(12)
    end
    p.ignisBeamAngle = ang
    p.ignisBeamMax = ignisUlt.CFG.totalDuration
    p.ignisBeamTimer = ignisUlt.CFG.totalDuration - 64
    p.ignisBeamScorchActive = true
    if deps.cam then deps.cam.followTarget(p.x + 65, p.y - 25) end
    return true

  elseif scene == "v1_modal_gameover_zombie" then
    progression.resetInMemory()
    deps.startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 4; world.seconds = 53; world.waveLevel = 2; world.kills = 106; world.goldEarned = 42
    p.hp = 0
    world.killerInfo = { id = "ZOMBIE", name = "Zumbi Operário", category = "HORDE", variant = 0, attackSource = "MELEE", damage = 20, pctHp = 10, color = "#2ecc71" }
    world.isGameOver = true
    world.runResult = { isNewRecord = false, newlyUnlocked = {}, score = 120 }
    if gameOverModal then
      if gameOverModal.setVerdictIndex then gameOverModal.setVerdictIndex(12) end
      if gameOverModal.setDeterministicTime then gameOverModal.setDeterministicTime(3.55) end
    end
    return true

  elseif scene == "v1_skin_showcase" then
    local targetType = qaCreatureOverride or "ZOMBIE"
    local isMiniBossTarget = worldMod.ENEMIES and worldMod.ENEMIES.miniBosses and (worldMod.ENEMIES.miniBosses[targetType] ~= nil)
    deps.startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.iFrames = 999999; p.hp = p.maxHp; p.auraLvl = 0; p.orbitals = 0
    for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 999999 end

    local px, py = p.x, p.y
    if isMiniBossTarget then
      local mbSpecs
      if targetType == "BLOOD_GARGOYLE" then
        mbSpecs = {
          { -145, -82,  1, "CHASE",    false, false, false, false },
          {  145, -82, -1, "CHASE",    false, false, false, false },
          { -162,   6,  1, "WINDUP",   false, false, false, false },
          {  162,   6, -1, "STRIKE",   false, false, false, false },
          { -104,  98,  1, "RECOVERY", false, false, false, false },
          {    0, 108,  1, "CHASE",    true,  false, false, false },
          {  108,  98, -1, "STRIKE",   true,  false, false, false },
          {  -68, -110, 1, "CHASE",    false, false, true,  false }, -- STONE statue
          {   72, -102, 1, "CHASE",    false, false, false, true  }, -- AIRBORNE swoop
          {    0, -148, 1, "CHASE",    false, true,  false, false }, -- hitFlash
        }
      else
        mbSpecs = {
          { -138, -78,  1, "CHASE",          false, false },
          {  138, -78, -1, "CHASE",          false, false },
          { -155,  14,  1, "WINDUP",         false, false },
          {  155,  14, -1, "STRIKE",         false, false },
          {  -95,  96,  1, "RECOVERY",       false, false },
          {   10, 108,  1, "CHASE",          true,  false },
          {  118,  96, -1, "STRIKE",         true,  false },
          {    0, -108, 1, "CHASE",          false, true  },
        }
      end
      for _, sp in ipairs(mbSpecs) do
        local e = spawner.spawnEnemy(world, worldMod, targetType, px + sp[1], py + sp[2])
        if e then
          e.facing = sp[3]; e.baseSpeed = 0; e.speed = 0
          e.actionState = sp[4]; e.enraged = sp[5]
          e.skillCd = 9999; e.stateTimer = 999
          if sp[6] then e.hitFlash = 8 end
          if sp[7] then e.isStoneForm = true end
          if sp[8] then e.isAirborne = true; e.elevZ = 22 end
          e.showcaseRole = "MB_STATE"
          e.showcaseAction = sp[4]
          e.showcaseEnraged = sp[5]
          e.showcaseFlash = sp[6]
          e.showcaseStone = sp[7] or false
          e.showcaseAirborne = sp[8] or false
          if targetType == "ARTILLERY_MECH" then
            local a = math.atan2(py - e.y, px - e.x)
            e.aimAngle = a; e.windupAngle = a; e.showcaseAimAngle = a
            e.facing = (math.cos(a) >= 0) and 1 or -1
            local isAttackPose = (sp[4] == "WINDUP" or sp[4] == "STRIKE")
            e.isSiegeMode = isAttackPose
            e.showcaseSiege = isAttackPose
            if isAttackPose then e.currentSkill = "BARRAGE" end
            e.lastFiredBarrel = sp[5] and "LOWER" or "UPPER"
            e.showcaseBarrel = e.lastFiredBarrel
            -- Spawn a frozen 7-bolt TECH fan emerging directly from the twin barrel muzzles on non-enraged STRIKE
            if sp[4] == "STRIKE" and not sp[5] then
              local ca, sa = math.cos(a), math.sin(a)
              local er = e.radius or 25
              local muzzleFwd = er * 1.48 + 4
              local activeSide = (e.lastFiredBarrel == "LOWER") and 0.26 or -0.26
              for i = 1, 7 do
                local ba = a + (i - 4) * 0.24
                local sideOff = (i < 4) and (-0.26 * er) or ((i > 4) and (0.26 * er) or (activeSide * er))
                local sx = e.x + ca * muzzleFwd - sa * sideOff
                local sy = e.y + sa * muzzleFwd + ca * sideOff
                world.enemyBullets[#world.enemyBullets + 1] = {
                  x = sx + math.cos(ba) * 26,
                  y = sy + math.sin(ba) * 26,
                  vx = 0, vy = 0, angle = ba,
                  radius = 6, dmg = 0, life = 999,
                  color = "#45d9ff", kind = "TECH", bulletType = "TECH",
                  owner = e, showcaseFreeze = true,
                }
              end
            end
          elseif targetType == "FIRE_INCINERATOR" then
            local a = math.atan2(py - e.y, px - e.x)
            e.aimAngle = a; e.windupAngle = a; e.showcaseAimAngle = a
            e.facing = (math.cos(a) >= 0) and 1 or -1
            if sp[4] == "WINDUP" then
              e.currentSkill = "STEAM_PURGE"
              e.castProgress = 0.72
              e.showcaseSkill = "STEAM_PURGE"
            elseif sp[4] == "STRIKE" then
              e.isFlamethrowing = true
              e.showcaseFlame = true
            end
          elseif targetType == "RUST_COLOSSUS" then
            if sp[4] == "WINDUP" then
              e.currentSkill = "BOULDER_TOSS"
              e.showcaseSkill = "BOULDER_TOSS"
            elseif sp[4] == "STRIKE" and not sp[5] then
              -- 2 frozen BOULDER projectiles matching the hoisted dark-basalt magma slab 1:1
              for _, bOff in ipairs({ { -38, -28 }, { 38, -28 } }) do
                world.enemyBullets[#world.enemyBullets + 1] = {
                  x = e.x + bOff[1], y = e.y + bOff[2],
                  vx = 0, vy = 0, radius = 12, dmg = 0,
                  life = 60, maxLife = 120, color = "#d35400",
                  kind = "BOULDER", bulletType = "BOULDER", isBoulder = true,
                  owner = e, showcaseFreeze = true,
                }
              end
            end
          elseif targetType == "HIGH_OCCULTIST" then
            if sp[4] == "STRIKE" and not sp[5] then
              for k = 0, 3 do
                local ang = k * (math.pi * 0.5) + math.pi * 0.25
                world.enemyBullets[#world.enemyBullets + 1] = {
                  x = e.x + math.cos(ang) * 44,
                  y = e.y + math.sin(ang) * 44,
                  vx = 0, vy = 0, angle = ang,
                  radius = 6, dmg = 0, life = 999,
                  color = "#e056fd", kind = "SHADOW_ORB", bulletType = "SHADOW_ORB",
                  owner = e, showcaseFreeze = true,
                }
              end
            end
          elseif targetType == "RUNIC_WARDEN" then
            if sp[4] == "STRIKE" and not sp[5] then
              for k = 0, 3 do
                local ang = k * (math.pi * 0.5) + math.pi * 0.25
                world.enemyBullets[#world.enemyBullets + 1] = {
                  x = e.x + math.cos(ang) * 48,
                  y = e.y + math.sin(ang) * 48,
                  vx = 0, vy = 0, angle = ang,
                  radius = 6, dmg = 0, life = 999,
                  color = "#00e5ed", kind = "RUNE_BOLT", bulletType = "RUNE_BOLT",
                  owner = e, showcaseFreeze = true,
                }
              end
            end
          elseif targetType == "SPECTRAL_STALKER" then
            if sp[4] == "WINDUP" then
              e.isStealthed = true
              e.showcaseStealth = true
            end
          elseif targetType == "QUANTUM_SLICER" then
            if sp[4] == "STRIKE" and not sp[5] then
              for k = 0, 3 do
                local ang = k * (math.pi * 0.5) + math.pi * 0.25
                world.enemyBullets[#world.enemyBullets + 1] = {
                  x = e.x + math.cos(ang) * 46,
                  y = e.y + math.sin(ang) * 46,
                  vx = 0, vy = 0, angle = ang,
                  radius = 7, dmg = 0, life = 999,
                  color = "#81ecec", kind = "QUANTUM_SHARD", bulletType = "QUANTUM_SHARD",
                  owner = e, showcaseFreeze = true,
                }
              end
            end
          elseif targetType == "VOID_PRECURSOR" then
            if sp[4] == "WINDUP" then
              e.currentSkill = "VORTEX"
              e.castProgress = 0.72
              e.showcaseSkill = "VORTEX"
            elseif sp[4] == "STRIKE" and not sp[5] then
              e.currentSkill = "VORTEX"
              e.showcaseSkill = "VORTEX"
              if world.voidVortices then
                world.voidVortices[#world.voidVortices + 1] = {
                  x = e.x + (e.facing or -1) * 60, y = e.y,
                  pullRadius = 46, coreRadius = 18, life = 999, maxLife = 999,
                  dmg = 0, pullStrength = 0, owner = e,
                }
              end
            end
          elseif targetType == "CHAOS_HERALD" then
            if sp[4] == "WINDUP" then
              e.currentSkill = "APOCALYPSE_SLAM"
              e.showcaseSkill = "APOCALYPSE_SLAM"
            elseif sp[4] == "STRIKE" and not sp[5] then
              e.currentSkill = "CHAOS_SPIRAL"
              e.spiralAngle = 0.35
              e.showcaseSkill = "CHAOS_SPIRAL"
              local er = e.radius or 30
              for k = 0, 3 do
                local ang = 0.35 + k * (math.pi * 0.5)
                world.enemyBullets[#world.enemyBullets + 1] = {
                  x = e.x + math.cos(ang) * (er * 1.56 + 10),
                  y = e.y + math.sin(ang) * (er * 1.56 + 10),
                  vx = 0, vy = 0, angle = ang,
                  radius = 7, dmg = 0, life = 999,
                  color = "#ff4757", kind = "CHAOS", bulletType = "CHAOS",
                  owner = e, showcaseFreeze = true,
                }
              end
            elseif sp[4] == "STRIKE" and sp[5] then
              e.currentSkill = "CHAOS_SPIRAL"
              e.spiralAngle = 0.25
              e.showcaseSkill = "CHAOS_SPIRAL"
            end
          end
        end
      end
      -- 2 ZOMBIE benchmarks for direct 2x Miniboss scale hierarchy check
      local z1 = spawner.spawnEnemy(world, worldMod, "ZOMBIE", px - 220, py - 24, { variant = 0 })
      local z2 = spawner.spawnEnemy(world, worldMod, "ZOMBIE", px + 220, py - 24, { variant = 1 })
      if z1 then z1.facing = 1; z1.baseSpeed = 0; z1.speed = 0; z1.showcaseRole = "BENCH" end
      if z2 then z2.facing = -1; z2.baseSpeed = 0; z2.speed = 0; z2.showcaseRole = "BENCH" end
    else
      local spawned = {}
      -- 6 normal specimens in CHASE (facing left & right)
      local chaseOffsets = {
        { -115, -55, 1 }, { -65, -80, 1 }, { 70, -78, -1 },
        { 118, -42, -1 }, { -122, 48, 1 }, { 122, 48, -1 },
      }
      for i, off in ipairs(chaseOffsets) do
        local e = spawner.spawnEnemy(world, worldMod, targetType, px + off[1], py + off[2], { variant = (i - 1) % 4 })
        if e then
          e.facing = off[3]; e.baseSpeed = 0; e.speed = 0; e.showcaseRole = "CHASE"
          if targetType == "CHAIN_FLAYER" then e.specialCd = 9999 end
          if targetType == "SHOOTER" then
            e.rangedCd = 9999; e.shootTimer = 0; e.burstRemaining = 0
            e.aimAngle = math.atan2(py - e.y, px - e.x); e.showcaseAimAngle = e.aimAngle
          end
          if targetType == "FORGE_PYREGUARD" then
            e.rangedCd = 9999; e.flameState = "chase"; e.flameTimer = 0
            e.flameAngle = math.atan2(py - e.y, px - e.x); e.aimAngle = e.flameAngle; e.showcaseAimAngle = e.flameAngle
          end
          if targetType == "NECRO" then
            e.rangedCd = 9999; e.shadowBoltTimer = 0; e.summonTimer = 0
            e.aimAngle = math.atan2(py - e.y, px - e.x); e.showcaseAimAngle = e.aimAngle
          end
          if targetType == "MAIDEN_THORNS" and i == 5 then
            e.combatState = "WINDUP"; e.showcaseRole = "WINDUP"
          end
          if targetType == "STALKER" then
            e.stalkerState = "EXPOSED"; e.dashState = "chase"; e.isTargetable = true
            e.moveAngle = math.atan2(py - e.y, px - e.x); e.showcaseMoveAngle = e.moveAngle
          end
          if targetType == "GOLEM" and (i == 5 or i == 6) then
            e.hp = math.max(1, math.floor((e.maxHp or 100) * 0.35))
          end
          if targetType == "BASALT_GARGOYLE" and i == 5 then
            e.isStoneForm = true; e.showcaseRole = "BASALT_STONE"
          end
          spawned[#spawned + 1] = e
        end
      end
      -- 2 special poses: EXPLODER shows FUSE; STALKER shows EMERGE_WINDUP + LUNGE/DASH; all others show WINDUP + STRIKE
      local specialOffsets = { { -58, 72, 1 }, { 62, 72, -1 } }
      for idx, off in ipairs(specialOffsets) do
        local e = spawner.spawnEnemy(world, worldMod, targetType, px + off[1], py + off[2])
        if e then
          e.facing = off[3]; e.baseSpeed = 0; e.speed = 0
          if targetType == "EXPLODER" then
            e.fuseState = "FUSE"; e.fuseTimer = 18; e.showcaseRole = "FUSE"
          elseif targetType == "STALKER" and idx == 1 then
            e.stalkerState = "EMERGE_WINDUP"; e.dashState = "aim"; e.isTargetable = true
            e.dashProgressOverride = 0.82; e.stalkerTimer = 6; e.combatState = "WINDUP"
            e.moveAngle = -0.35; e.dashAngle = -0.35; e.showcaseMoveAngle = -0.35
            e.showcaseRole = "STALKER_WINDUP"
          elseif targetType == "STALKER" and idx == 2 then
            e.stalkerState = "LUNGE"; e.dashState = "dashing"; e.isTargetable = true
            e.combatState = "STRIKE"; e.moveAngle = -2.65; e.dashAngle = -2.65; e.showcaseMoveAngle = -2.65
            e.showcaseRole = "STALKER_DASH"
          elseif targetType == "SHOOTER" and idx == 1 then
            local a = math.atan2(py - e.y, px - e.x)
            e.combatState = "WINDUP"; e.rangedCd = 9999; e.shootTimer = 100; e.burstRemaining = 0
            e.aimAngle = a; e.showcaseAimAngle = a; e.showcaseRole = "SHOOTER_CHARGE"
          elseif targetType == "SHOOTER" and idx == 2 then
            local a = math.atan2(py - e.y, px - e.x)
            e.combatState = "STRIKE"; e.rangedCd = 9999; e.shootTimer = 0; e.burstRemaining = 2; e.burstCd = 999
            e.aimAngle = a; e.showcaseAimAngle = a; e.showcaseRole = "SHOOTER_BURST"
            -- Place 2 frozen TECH bolts emerging directly from the muzzle tip along aimAngle
            local muzzleDist = (e.radius or 14) * 1.62 + 8
            for k = 0, 1 do
              local d = muzzleDist + 10 + k * 22
              world.enemyBullets[#world.enemyBullets + 1] = {
                x = e.x + math.cos(a) * d,
                y = e.y + math.sin(a) * d,
                vx = 0, vy = 0, angle = a,
                radius = 5, dmg = 0, life = 999,
                color = "#ff5944", kind = "TECH", bulletType = "TECH",
                owner = e, showcaseFreeze = true,
              }
            end
          elseif targetType == "FORGE_PYREGUARD" and idx == 1 then
            local a = math.atan2(py - e.y, px - e.x)
            e.flameState = "aim"; e.flameTimer = 10; e.rangedCd = 9999
            e.flameAngle = a; e.aimAngle = a; e.showcaseAimAngle = a; e.showcaseRole = "PYRO_AIM"
          elseif targetType == "FORGE_PYREGUARD" and idx == 2 then
            local a = math.atan2(py - e.y, px - e.x)
            e.flameState = "firing"; e.flameFireTimer = 999; e.rangedCd = 9999
            e.flameAngle = a; e.aimAngle = a; e.showcaseAimAngle = a; e.showcaseRole = "PYRO_FIRE"
          elseif targetType == "NECRO" and idx == 1 then
            local a = math.atan2(py - e.y, px - e.x)
            e.combatState = "WINDUP"; e.rangedCd = 9999; e.shadowBoltTimer = 118; e.summonTimer = 0
            e.aimAngle = a; e.showcaseAimAngle = a; e.showcaseRole = "NECRO_CAST"
            -- Frozen SHADOW_ORB emerging straight from the aimed horned-skull staff tip (1.44*R)
            local er = e.radius or 15
            local pivY = e.y - 0.32 * er
            local d = 1.44 * er + 18
            world.enemyBullets[#world.enemyBullets + 1] = {
              x = e.x + math.cos(a) * d,
              y = pivY + math.sin(a) * d,
              vx = 0, vy = 0, angle = a,
              radius = 6.5, dmg = 0, life = 999,
              color = "#9b59b6", kind = "SHADOW_ORB", bulletType = "SHADOW_ORB",
              owner = e, showcaseFreeze = true,
            }
          elseif targetType == "NECRO" and idx == 2 then
            e.combatState = "CHASE"; e.rangedCd = 9999; e.shadowBoltTimer = 0; e.summonTimer = 140
            e.showcaseRole = "NECRO_SUMMON"
          elseif targetType == "TOLL_BELLRINGER" and idx == 1 then
            e.combatState = "WINDUP"; e.rangedCd = 9999; e.rangedCastTimer = 18; e.bellTimer = 96
            e.showcaseRole = "BELL_TOLL"
          elseif targetType == "TOLL_BELLRINGER" and idx == 2 then
            e.combatState = "WINDUP"; e.rangedCd = 9999; e.rangedCastTimer = 18; e.bellTimer = 96
            e.showcaseRole = "BELL_CAST"
            local er = e.radius or 15
            local bx = e.x + (e.facing or -1) * (0.72 * er + 20)
            local by = e.y + 0.06 * er
            world.enemyBullets[#world.enemyBullets + 1] = {
              x = bx, y = by, vx = 0, vy = 0, angle = (e.facing < 0) and math.pi or 0,
              radius = 5.5, dmg = 0, life = 999,
              color = "#ffd54f", kind = "BELL_WAVE", bulletType = "BELL_WAVE",
              owner = e, showcaseFreeze = true,
            }
          elseif targetType == "RUNE_SCRIBE" and idx == 1 then
            e.combatState = "WINDUP"; e.rangedCd = 9999; e.rangedCastTimer = 18
            e.showcaseRole = "SCRIBE_WINDUP"
          elseif targetType == "RUNE_SCRIBE" and idx == 2 then
            e.combatState = "WINDUP"; e.rangedCd = 9999; e.rangedCastTimer = 18
            e.showcaseRole = "SCRIBE_CAST"
            local er = e.radius or 15
            local f = e.facing or -1
            local gx = e.x + f * 0.58 * er
            local gy = e.y + 0.02 * er
            local baseAng = (f < 0) and math.pi or 0
            for s = -1, 1 do
              local ang = baseAng + s * 0.25
              world.enemyBullets[#world.enemyBullets + 1] = {
                x = gx + math.cos(ang) * 22,
                y = gy + math.sin(ang) * 22,
                vx = 0, vy = 0, angle = ang,
                radius = 5.5, dmg = 0, life = 999,
                color = "#70a1ff", kind = "RUNE_BOLT", bulletType = "RUNE_BOLT",
                owner = e, showcaseFreeze = true,
              }
            end
          elseif targetType == "SNIPER_CULTIST" and idx == 1 then
            local a = math.atan2(py - e.y, px - e.x)
            e.sniperAimAngle = a; e.aimAngle = a; e.showcaseAimAngle = a
            e.sniperCharge = 0.62; e.rangedCd = 9999
            e.facing = (math.cos(a) >= 0) and 1 or -1
            e.showcaseRole = "SNIPER_CHARGE"
          elseif targetType == "SNIPER_CULTIST" and idx == 2 then
            local a = math.atan2(py - e.y, px - e.x)
            e.sniperAimAngle = a; e.aimAngle = a; e.showcaseAimAngle = a
            e.sniperCharge = 0.92; e.rangedCd = 9999
            e.facing = (math.cos(a) >= 0) and 1 or -1
            e.showcaseRole = "SNIPER_LOCK"
            local er = e.radius or 14
            local d = 1.40 * er + 26
            world.enemyBullets[#world.enemyBullets + 1] = {
              x = e.x + math.cos(a) * d,
              y = (e.y - 0.10 * er) + math.sin(a) * d,
              vx = 0, vy = 0, angle = a,
              radius = 6, dmg = 0, life = 999,
              color = "#a29bfe", kind = "SNIPER_ARROW", bulletType = "SNIPER_ARROW",
              owner = e, showcaseFreeze = true,
            }
          elseif targetType == "MIRROR_BANSHEE" and idx == 1 then
            e.combatState = "WINDUP"; e.rangedCd = 9999; e.rangedCastTimer = 18; e.hasMirrored = true
            e.showcaseRole = "BANSHEE_WAIL"
            local decoy = spawner.spawnEnemy(world, worldMod, "MIRROR_BANSHEE", e.x - 42, e.y - 14, { isDecoy = true })
            if decoy then
              decoy.baseSpeed = 0; decoy.speed = 0; decoy.facing = e.facing
              decoy.rangedCd = 9999; decoy.hasMirrored = true
              decoy.showcaseRole = "BANSHEE_DECOY"
            end
          elseif targetType == "MIRROR_BANSHEE" and idx == 2 then
            e.combatState = "WINDUP"; e.rangedCd = 9999; e.rangedCastTimer = 18; e.hasMirrored = true
            e.showcaseRole = "BANSHEE_CAST"
            local er = e.radius or 13
            local f = e.facing or -1
            world.enemyBullets[#world.enemyBullets + 1] = {
              x = e.x + f * (0.78 * er + 20),
              y = e.y - 0.14 * er,
              vx = 0, vy = 0, angle = (f < 0) and math.pi or 0,
              radius = 5, dmg = 0, life = 999,
              color = "#8be7ff", kind = "MIRROR_SHARD", bulletType = "MIRROR_SHARD",
              owner = e, showcaseFreeze = true,
            }
          elseif targetType == "VOID_SCAVENGER" and idx == 1 then
            e.combatState = "WINDUP"; e.showcaseRole = "SCAV_WINDUP"
          elseif targetType == "VOID_SCAVENGER" and idx == 2 then
            e.combatState = "CHASE"; e.eatenGemsCount = 5; e.showcaseRole = "SCAV_LOADED"
          elseif targetType == "CURSED_CHEST" and idx == 1 then
            e.isAwakeMimic = false; e.combatState = "CHASE"; e.showcaseRole = "MIMIC_SLEEP"
          elseif targetType == "CURSED_CHEST" and idx == 2 then
            e.isAwakeMimic = true; e.combatState = "WINDUP"; e.showcaseRole = "MIMIC_WINDUP"
          elseif targetType == "MAIDEN_THORNS" and idx == 1 then
            e.combatState = "CHASE"; e.spikeHits = 4; e.spikeBurstTimer = 0; e.showcaseRole = "MAIDEN_WARNING"
          elseif targetType == "MAIDEN_THORNS" and idx == 2 then
            e.combatState = "CHASE"; e.spikeHits = 0; e.spikeBurstTimer = 18; e.showcaseRole = "MAIDEN_BURST"
            -- 8 radial THORN_SPIKE needles matching the 360° burst 1:1
            for k = 0, 7 do
              local ang = k * (math.pi / 4)
              local dist = 36
              world.enemyBullets[#world.enemyBullets + 1] = {
                x = e.x + math.cos(ang) * dist,
                y = e.y + math.sin(ang) * dist,
                vx = 0, vy = 0, angle = ang,
                radius = 5, dmg = 0, life = 999,
                color = "#a55eea", kind = "THORN_SPIKE", bulletType = "THORN_SPIKE",
                owner = e, showcaseFreeze = true,
              }
            end
          elseif targetType == "CHAIN_FLAYER" and idx == 1 then
            e.combatState = "WINDUP"; e.hookWindup = true; e.specialCd = 9999; e.showcaseRole = "WINDUP"
          elseif targetType == "CHAIN_FLAYER" and idx == 2 then
            e.combatState = "CHASE"; e.hookWindup = false; e.specialCd = 9999; e.showcaseRole = "THROW"
            e.facing = -1
            local pR = e.radius or 16
            local hx = e.x + e.facing * pR * 0.68
            local hy = e.y + pR * (-0.02)
            local tx = hx - 66
            local ty = hy + 38
            local ang = math.atan2(ty - hy, tx - hx)
            local hook = {
              x = tx, y = ty, vx = 0, vy = 0, angle = ang,
              radius = 7, dmg = 0, life = 999,
              color = "#dfe4ea", kind = "CHAIN_HOOK", bulletType = "CHAIN_HOOK",
              parentEntity = e, owner = e, parentX = hx, parentY = hy,
              anchorLocalX = 0.68, anchorLocalY = -0.02,
              showcaseFreeze = true,
            }
            e.activeChainHook = hook
            world.enemyBullets[#world.enemyBullets + 1] = hook
          elseif idx == 1 then
            e.combatState = "WINDUP"; e.showcaseRole = "WINDUP"
          else
            e.combatState = "STRIKE"; e.showcaseRole = "STRIKE"
          end
          spawned[#spawned + 1] = e
        end
      end
      -- 1 Elite + 1 hitFlash specimen
      local elite = spawner.spawnEnemy(world, worldMod, targetType, px - 148, py + 4, { isElite = true })
      if elite then
        elite.facing = 1; elite.baseSpeed = 0; elite.speed = 0; elite.showcaseRole = "ELITE"
        if targetType == "CHAIN_FLAYER" then elite.specialCd = 9999 end
        if targetType == "STALKER" then
          elite.stalkerState = "EXPOSED"; elite.dashState = "chase"; elite.isTargetable = true
          elite.moveAngle = 0; elite.showcaseMoveAngle = 0
        end
      end
      local flashMob = spawner.spawnEnemy(world, worldMod, targetType, px + 150, py + 4)
      if flashMob then
        flashMob.facing = -1; flashMob.baseSpeed = 0; flashMob.speed = 0; flashMob.hitFlash = 8; flashMob.showcaseRole = "FLASH"
        if targetType == "CHAIN_FLAYER" then flashMob.specialCd = 9999 end
        if targetType == "STALKER" then
          flashMob.stalkerState = "EXPOSED"; flashMob.dashState = "chase"; flashMob.isTargetable = true
          flashMob.moveAngle = math.pi; flashMob.showcaseMoveAngle = math.pi
        end
        if targetType == "GOLEM" then
          flashMob.hp = math.max(1, math.floor((flashMob.maxHp or 100) * 0.35))
        end
      end

      -- 2 ZOMBIE benchmarks off to the sides when showcasing another creature
      if targetType ~= "ZOMBIE" then
        local z1 = spawner.spawnEnemy(world, worldMod, "ZOMBIE", px - 188, py - 58, { variant = 0 })
        local z2 = spawner.spawnEnemy(world, worldMod, "ZOMBIE", px + 188, py - 58, { variant = 1 })
        if z1 then z1.facing = 1; z1.baseSpeed = 0; z1.speed = 0; z1.showcaseRole = "BENCH" end
        if z2 then z2.facing = -1; z2.baseSpeed = 0; z2.speed = 0; z2.showcaseRole = "BENCH" end
      end
    end

    world.grid:rebuild(world.enemies)
    world.seconds = 45; world.hordeSeconds = 45; world.waveLevel = 3; world.nextBossIdx = 5; world.kills = 120
    return true

  elseif scene == "v1_modal_victory" then
    deps.startNewMatch("KNIGHT", { theme = "ABYSS", sandboxMode = true, noInitialWave = true, noMeta = true })
    local world = deps.getWorld()
    local p = playerMod.player
    p.level = 24; world.seconds = 560; world.waveLevel = 10; world.kills = 2140; world.goldEarned = 920
    p.evolvedHammer = true; p.evolvedAura = true; p.auraLvl = 5; p.hasArmorPassive = true; p.critChance = 0.25
    playerMod.applyUpgradeEffect("armor", p)
    playerMod.applyUpgradeEffect("crit", p)
    world.bossesDefeatedThisRun = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true }
    world.victoryOverlay = true
    world.isVictory = true
    deps.finalizeRunEnd(true)
    world.victoryInputLockTimer = 0
    if victoryModal then
      if victoryModal.setDeterministicTime then victoryModal.setDeterministicTime(2.5) end
      if victoryModal.setHonorsOpen then victoryModal.setHonorsOpen(false) end
    end
    return true

  elseif scene == "v1_bestiary_apophis" then
    progression.resetInMemory()
    progression.recordCreatureKill("BOSS_1")
    progression.recordCreatureKill("BOSS_5")
    progression.recordCreatureKill("BOSS_2")
    progression.markAllBestiarySeen()
    bestiaryScreen.setCategory("BOSS")
    bestiaryScreen.open("BOSS_5")
    bestiaryScreen.setDeterministicTime(1.2)
    deps.setUiScreen("BESTIARY")
    return true

  elseif scene == "v1_achievements_apophis" or scene == "v1_achievements_all_bosses" then
    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.devSeedMockBestRun()
    progression.setGold(5400)
    progression.markAllAchievementsSeen()
    achievementsScreen.open("boss")
    achievementsScreen.selectAchievement(scene == "v1_achievements_apophis" and "boss_sandworm" or "all_bosses_slain")
    achievementsScreen.setDeterministicTime(1.2)
    deps.setUiScreen("ACHIEVEMENTS")
    return true
  end

  return false
end

function qa.stepParityScript(scene, frame, deps)
  if not qa.isParityScenario(scene) then return false end
  local input = deps.input
  local p = deps.playerMod.player
  local world = deps.getWorld()

  if scene == "v1_skin_showcase" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 999999 end
    end
    if world and world.enemies then
      for _, e in ipairs(world.enemies) do
        e.speed = 0; e.vx = 0; e.vy = 0
        if e.showcaseRole == "MB_STATE" then
          e.actionState = e.showcaseAction
          e.enraged = e.showcaseEnraged
          e.isStoneForm = e.showcaseStone or false
          e.isAirborne = e.showcaseAirborne or false
          e.elevZ = e.showcaseAirborne and 22 or 0
          e.skillCd = 9999; e.stateTimer = 999
          if e.showcaseFlash then e.hitFlash = 8 end
          if e.baseType == "ARTILLERY_MECH" then
            if e.showcaseAimAngle then
              e.aimAngle = e.showcaseAimAngle
              e.windupAngle = e.showcaseAimAngle
              e.facing = (math.cos(e.showcaseAimAngle) >= 0) and 1 or -1
            end
            e.isSiegeMode = e.showcaseSiege or false
            if e.showcaseSiege then e.currentSkill = "BARRAGE" end
            if e.showcaseBarrel then e.lastFiredBarrel = e.showcaseBarrel end
          elseif e.baseType == "FIRE_INCINERATOR" then
            if e.showcaseAimAngle then
              e.aimAngle = e.showcaseAimAngle
              e.windupAngle = e.showcaseAimAngle
              e.facing = (math.cos(e.showcaseAimAngle) >= 0) and 1 or -1
            end
            if e.showcaseSkill then
              e.currentSkill = e.showcaseSkill
              e.castProgress = 0.72
            end
            e.isFlamethrowing = e.showcaseFlame or false
          elseif e.baseType == "RUST_COLOSSUS" then
            if e.showcaseSkill then e.currentSkill = e.showcaseSkill end
          elseif e.baseType == "SPECTRAL_STALKER" then
            if e.showcaseStealth then e.isStealthed = true end
          elseif e.baseType == "VOID_PRECURSOR" then
            if e.showcaseSkill then
              e.currentSkill = e.showcaseSkill
              e.castProgress = 0.72
            end
          elseif e.baseType == "CHAOS_HERALD" then
            if e.showcaseSkill then
              e.currentSkill = e.showcaseSkill
              if e.showcaseSkill == "CHAOS_SPIRAL" then
                e.spiralAngle = e.enraged and 0.25 or 0.35
              end
            end
          end
        elseif e.showcaseRole == "STALKER_WINDUP" then
          e.stalkerState = "EMERGE_WINDUP"; e.dashState = "aim"; e.isTargetable = true
          e.dashProgressOverride = 0.82; e.stalkerTimer = 6; e.combatState = "WINDUP"
          e.moveAngle = e.showcaseMoveAngle or -0.35; e.dashAngle = e.moveAngle
        elseif e.showcaseRole == "STALKER_DASH" then
          e.stalkerState = "LUNGE"; e.dashState = "dashing"; e.isTargetable = true
          e.combatState = "STRIKE"; e.moveAngle = e.showcaseMoveAngle or -2.65; e.dashAngle = e.moveAngle
        elseif e.showcaseRole == "FUSE" then
          e.fuseState = "FUSE"; e.fuseTimer = 18
        elseif e.showcaseRole == "SHOOTER_CHARGE" then
          e.combatState = "WINDUP"; e.rangedCd = 9999; e.shootTimer = 100; e.burstRemaining = 0
          e.aimAngle = e.showcaseAimAngle or -0.32
        elseif e.showcaseRole == "SHOOTER_BURST" then
          e.combatState = "STRIKE"; e.rangedCd = 9999; e.shootTimer = 0; e.burstRemaining = 2; e.burstCd = 999
          e.aimAngle = e.showcaseAimAngle or -2.82
        elseif e.showcaseRole == "CHASE" and e.baseType == "SHOOTER" then
          e.rangedCd = 9999; e.shootTimer = 0; e.burstRemaining = 0
          if e.showcaseAimAngle then e.aimAngle = e.showcaseAimAngle end
        elseif (e.showcaseRole == "ELITE" or e.showcaseRole == "FLASH") and e.baseType == "SHOOTER" then
          e.rangedCd = 9999; e.shootTimer = 0; e.burstRemaining = 0
        elseif e.showcaseRole == "PYRO_AIM" then
          e.flameState = "aim"; e.flameTimer = 10; e.rangedCd = 9999
          if e.showcaseAimAngle then e.flameAngle = e.showcaseAimAngle; e.aimAngle = e.showcaseAimAngle end
        elseif e.showcaseRole == "PYRO_FIRE" then
          e.flameState = "firing"; e.flameFireTimer = 999; e.rangedCd = 9999
          if e.showcaseAimAngle then e.flameAngle = e.showcaseAimAngle; e.aimAngle = e.showcaseAimAngle end
        elseif e.showcaseRole == "CHASE" and e.baseType == "FORGE_PYREGUARD" then
          e.flameState = "chase"; e.rangedCd = 9999
          if e.showcaseAimAngle then e.flameAngle = e.showcaseAimAngle; e.aimAngle = e.showcaseAimAngle end
        elseif (e.showcaseRole == "ELITE" or e.showcaseRole == "FLASH") and e.baseType == "FORGE_PYREGUARD" then
          e.flameState = "chase"; e.rangedCd = 9999
        elseif e.showcaseRole == "MAIDEN_WARNING" then
          e.combatState = "CHASE"; e.spikeHits = 4; e.spikeBurstTimer = 0
        elseif e.showcaseRole == "MAIDEN_BURST" then
          e.combatState = "CHASE"; e.spikeHits = 0; e.spikeBurstTimer = 18
        elseif e.showcaseRole == "WINDUP" then
          e.combatState = "WINDUP"
          if e.baseType == "CHAIN_FLAYER" then e.hookWindup = true; e.specialCd = 9999 end
        elseif e.showcaseRole == "THROW" then
          e.combatState = "CHASE"; e.hookWindup = false; e.specialCd = 9999
          if e.activeChainHook then e.activeChainHook.life = 999 end
        elseif e.showcaseRole == "CHASE" and e.baseType == "CHAIN_FLAYER" then
          e.specialCd = 9999
        elseif e.showcaseRole == "STRIKE" then
          e.combatState = "STRIKE"
        elseif e.showcaseRole == "BASALT_STONE" then
          e.isStoneForm = true; e.combatState = "CHASE"
        elseif e.showcaseRole == "NECRO_CAST" then
          e.combatState = "WINDUP"; e.rangedCd = 9999; e.shadowBoltTimer = 118; e.summonTimer = 0
          if e.showcaseAimAngle then e.aimAngle = e.showcaseAimAngle end
        elseif e.showcaseRole == "NECRO_SUMMON" then
          e.combatState = "CHASE"; e.rangedCd = 9999; e.shadowBoltTimer = 0; e.summonTimer = 140
        elseif e.baseType == "NECRO" and (e.showcaseRole == "CHASE" or e.showcaseRole == "ELITE") then
          e.rangedCd = 9999; e.shadowBoltTimer = 0; e.summonTimer = 0
          if e.showcaseAimAngle then e.aimAngle = e.showcaseAimAngle end
        elseif e.showcaseRole == "FLASH" and e.baseType == "NECRO" then
          e.hitFlash = 8; e.rangedCd = 9999; e.shadowBoltTimer = 0; e.summonTimer = 0
        elseif e.showcaseRole == "BELL_TOLL" or e.showcaseRole == "BELL_CAST" then
          e.combatState = "WINDUP"; e.rangedCd = 9999; e.rangedCastTimer = 18; e.bellTimer = 96
        elseif e.baseType == "TOLL_BELLRINGER" and (e.showcaseRole == "CHASE" or e.showcaseRole == "ELITE") then
          e.rangedCd = 9999; e.rangedCastTimer = 0; e.bellTimer = 0
        elseif e.showcaseRole == "FLASH" and e.baseType == "TOLL_BELLRINGER" then
          e.hitFlash = 8; e.rangedCd = 9999; e.rangedCastTimer = 0; e.bellTimer = 0
        elseif e.showcaseRole == "SCRIBE_WINDUP" or e.showcaseRole == "SCRIBE_CAST" then
          e.combatState = "WINDUP"; e.rangedCd = 9999; e.rangedCastTimer = 18
        elseif e.baseType == "RUNE_SCRIBE" and (e.showcaseRole == "CHASE" or e.showcaseRole == "ELITE") then
          e.rangedCd = 9999; e.rangedCastTimer = 0
        elseif e.showcaseRole == "FLASH" and e.baseType == "RUNE_SCRIBE" then
          e.hitFlash = 8; e.rangedCd = 9999; e.rangedCastTimer = 0
        elseif e.showcaseRole == "SNIPER_CHARGE" then
          e.rangedCd = 9999; e.sniperCharge = 0.62
          if e.showcaseAimAngle then
            e.sniperAimAngle = e.showcaseAimAngle; e.aimAngle = e.showcaseAimAngle
            e.facing = (math.cos(e.showcaseAimAngle) >= 0) and 1 or -1
          end
        elseif e.showcaseRole == "SNIPER_LOCK" then
          e.rangedCd = 9999; e.sniperCharge = 0.92
          if e.showcaseAimAngle then
            e.sniperAimAngle = e.showcaseAimAngle; e.aimAngle = e.showcaseAimAngle
            e.facing = (math.cos(e.showcaseAimAngle) >= 0) and 1 or -1
          end
        elseif e.baseType == "SNIPER_CULTIST" and (e.showcaseRole == "CHASE" or e.showcaseRole == "ELITE") then
          e.rangedCd = 9999; e.sniperCharge = 0
          local fa = (e.facing < 0) and math.pi or 0
          e.sniperAimAngle = fa; e.aimAngle = fa
        elseif e.showcaseRole == "FLASH" and e.baseType == "SNIPER_CULTIST" then
          e.hitFlash = 8; e.rangedCd = 9999; e.sniperCharge = 0
          local fa = (e.facing < 0) and math.pi or 0
          e.sniperAimAngle = fa; e.aimAngle = fa
        elseif e.showcaseRole == "BANSHEE_WAIL" or e.showcaseRole == "BANSHEE_CAST" then
          e.combatState = "WINDUP"; e.rangedCd = 9999; e.rangedCastTimer = 18; e.hasMirrored = true
        elseif e.showcaseRole == "BANSHEE_DECOY" then
          e.isDecoy = true; e.rangedCd = 9999; e.rangedCastTimer = 0; e.hasMirrored = true
        elseif e.baseType == "MIRROR_BANSHEE" and (e.showcaseRole == "CHASE" or e.showcaseRole == "ELITE") then
          e.rangedCd = 9999; e.rangedCastTimer = 0; e.hasMirrored = true
        elseif e.showcaseRole == "FLASH" and e.baseType == "MIRROR_BANSHEE" then
          e.hitFlash = 8; e.rangedCd = 9999; e.rangedCastTimer = 0; e.hasMirrored = true
        elseif e.showcaseRole == "SCAV_WINDUP" then
          e.combatState = "WINDUP"
        elseif e.showcaseRole == "SCAV_LOADED" then
          e.combatState = "CHASE"; e.eatenGemsCount = 5
        elseif e.showcaseRole == "FLASH" and e.baseType == "VOID_SCAVENGER" then
          e.hitFlash = 8; e.eatenGemsCount = 0
        elseif e.showcaseRole == "MIMIC_SLEEP" then
          e.isAwakeMimic = false; e.combatState = "CHASE"
        elseif e.showcaseRole == "MIMIC_WINDUP" then
          e.isAwakeMimic = true; e.combatState = "WINDUP"
        elseif e.baseType == "CURSED_CHEST" and (e.showcaseRole == "CHASE" or e.showcaseRole == "ELITE") then
          e.isAwakeMimic = true
        elseif e.showcaseRole == "FLASH" and e.baseType == "CURSED_CHEST" then
          e.hitFlash = 8; e.isAwakeMimic = true
        elseif e.showcaseRole == "FLASH" then
          e.hitFlash = 8
          if e.baseType == "STALKER" then
            e.stalkerState = "EXPOSED"; e.dashState = "chase"; e.isTargetable = true
            e.moveAngle = e.showcaseMoveAngle or math.pi
          end
        elseif e.baseType == "STALKER" and (e.showcaseRole == "CHASE" or e.showcaseRole == "ELITE") then
          e.stalkerState = "EXPOSED"; e.dashState = "chase"; e.isTargetable = true
          if e.showcaseMoveAngle then e.moveAngle = e.showcaseMoveAngle end
        end
      end
    end
  elseif scene == "v1_gameplay_horde_desktop"
    or scene == "v1_gameplay_desert_miniboss"
    or scene == "v1_gameplay_highlands_pickups"
    or scene == "v1_gameplay_blood_altar" then
    input.x = math.cos(frame * 0.04) * 0.55
    input.y = math.sin(frame * 0.04) * 0.55
    if p then p.iFrames = 999999; p.hp = p.maxHp end
    if frame == 32 and world then
      deps.playerMod.triggerSkill(nil, deps.cam, input, nil, world.bullets, world.enemies)
    end
  elseif scene == "v1_gameplay_kragdor_draw" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.facing = 1
      p.axeDrawMax = 58
      p.axeDrawTimer = 58 * (1 - 0.45)
      p.axeAngle = 0
    end
    if deps.cam then
      deps.cam.setZoom(deps.cam.baseZoom * 1.65)
      if p then deps.cam.followTarget(p.x, p.y) end
    end
  elseif scene == "v1_gameplay_kael_ult" then
    input.x = math.cos(frame * 0.05) * 0.85
    input.y = math.sin(frame * 0.05) * 0.55
    if frame == 8 and world then
      deps.playerMod.triggerSkill({ ignoreCursor = true }, deps.cam, input, nil, world.bullets, world.enemies)
    end
  elseif scene == "v1_gameplay_ignis_ult_active" or scene == "v1_gameplay_ignis_ult_strafe_active" then
    local ignisUlt = require("src.render.ignisUlt")
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0; p.facing = 1
      p.ignisBeamMax = ignisUlt.CFG.totalDuration
      p.ignisBeamTimer = ignisUlt.CFG.totalDuration - (scene == "v1_gameplay_ignis_ult_strafe_active" and 64 or 52)
      p.ignisBeamScorchActive = true
      p.skillCd = 340
    end
    if world then world.waveAnnouncement = nil end
  elseif scene == "v1_gameplay_ignis_ult_scorch_hot" or scene == "v1_gameplay_ignis_ult_scorch_cool" then
    local ignisUlt = require("src.render.ignisUlt")
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0; p.facing = 1
    end
    if world then world.waveAnnouncement = nil end
    local s = ignisUlt.getScorchTrail(1)
    if s then
      s.postAge = (scene == "v1_gameplay_ignis_ult_scorch_hot") and 16 or 145
      s.activeAge = s.activeAge + 0.35
    end
  elseif scene == "v1_gameplay_mobile" then
    if p then p.iFrames = 999999; p.hp = p.maxHp end
    if frame == 32 and world then
      deps.playerMod.triggerSkill(nil, deps.cam, input, nil, world.bullets, world.enemies)
    end
  elseif BOSS1_INTRO_SCENES[scene] then
    local cfg = BOSS1_INTRO_SCENES[scene]
    local introMod = require("src.render.bosses.vampireLordIntro")
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      world.waveAnnouncement = nil
      local b = world.currentBoss
      if b and p then
        applyBoss1IntroQaState(b, cfg, p)
        world.bossIntroSkipHintForce = (cfg.forceSkipHint == true)
        if cfg.cemeteryTransition then
          require("src.render.environment").setTransitionProgress(cfg.cemeteryTransition, world.frameCount or 0)
          for idx, de in ipairs(world.dyingEnemies or {}) do
            local frac = 0.34 + ((idx - 1) % 4) * 0.14
            de.timer = (de.maxTimer or 48) * frac
            de.vx = 0; de.vy = 0
          end
        end
        if cfg.addShockwave and world.bossShockwaves then
          for _, sw in ipairs(world.bossShockwaves) do
            sw.x = b.x; sw.y = b.y + introMod.MIRROR_Y; sw.radius = 115; sw.speed = 0
          end
        end
      end
    end
  elseif BOSS1_DEATH_SCENES[scene] then
    local cfg = BOSS1_DEATH_SCENES[scene]
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      world.waveAnnouncement = nil
      local b = world.currentBoss
      if b and p then
        b.x = p.x + 115; b.y = p.y - 14; b.facing = -1
        b.hp = 0
        b.actionState = "DEATH_COLLAPSE"
        b.deathMaxTimer = 300
        b.deathTimer = 300 * (1 - cfg.progress)
        b.deathProgress = cfg.progress
        b.defeatProgress = cfg.progress
        b.deathSeed = 1337
        b.deathBeatCloud = (cfg.progress >= 0.20)
        b.deathBeatScatter = (cfg.progress >= 0.45)
        b.deathBeatFade = (cfg.progress >= 0.85)
        b.deathPoolsLaid = (cfg.progress >= 0.45)
        b.isTargetable = false
        b.isVulnerable = false
        b.titleTimer = 0
      end
    end
  elseif scene == "v1_boss2_death_matrix" then
    return true
  elseif scene == "v1_boss2_death_relic" then
    input.x = 0; input.y = 0
    local dw, dh = love.graphics.getDimensions()
    local isPortrait = (deps.cam and deps.cam.viewH > deps.cam.viewW) or (dh > dw)
    if p then
      if isPortrait then
        p.x = 0; p.y = -96
      else
        p.x = -215; p.y = 32
      end
      p.vx = 0; p.vy = 0; p.facing = 1; p.iFrames = 999999; p.hp = p.maxHp
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world and world.boss2PostDeathMist then
      world.boss2PostDeathMist.timer = 36
    end
    if world and world.activeBark then
      world.activeBark.timer = 180; world.activeBark.maxTimer = 240
    end
  elseif BOSS2_DEATH_SCENES[scene] then
    local cfg = BOSS2_DEATH_SCENES[scene]
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      world.waveAnnouncement = nil
      local b = world.currentBoss
      if b and p then
        applyBoss2DeathQaState(b, cfg, p)
      end
    end
  elseif BOSS2_INTRO_SCENES[scene] then
    local cfg = BOSS2_INTRO_SCENES[scene]
    local introMod = require("src.render.bosses.abyssalMonolithIntro")
    local gc = require("src.render.groundCracks")
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      world.waveAnnouncement = nil
      local b = world.currentBoss
      if b and p then
        b.actionState = "SPAWN_INTRO"
        b.introDuration = 360
        b.introTimer = 360 * (1 - cfg.progress)
        b.introAnimFrame = 45
        b.isTargetable = false
        b.x = p.x + 170; b.y = p.y - 20; b.facing = -1
        b.titleTimer = cfg.titleTimer
        b.titleMaxTimer = 180
        b.hasStartedIntro = true
        b.hasEmergedSfx = cfg.progress >= 0.275
        b.hasTriggeredTitle = cfg.titleTimer > 0
        b.hasRoared = cfg.progress >= 0.875
        b.introBeatTear = true
        b.introBeatHandL = true
        b.introBeatEye = true
        b.introBeatHandR = true
        b.introBeatHoist1 = true
        b.introBeatCircuit = true
        b.introBeatTitle = true
        b.introBeatBreakout = true
        b.introBeatWings = true
        b.introBeatRoar = true
        b.introBeatCrater = true
        for i, o in ipairs(b.orbitals or {}) do
          local ang = ((i - 1) / math.max(1, #b.orbitals)) * (math.pi * 2) + 0.45
          o.angle = ang; o.orbitAngle = ang; o.dist = 114; o.isTargetable = false
          o.x = b.x + math.cos(ang) * 114
          o.y = b.y + math.sin(ang) * 114
        end
        if cfg.addShockwave and world.bossShockwaves then
          for _, sw in ipairs(world.bossShockwaves) do
            sw.x = b.x; sw.y = b.y + introMod.FISSURE_Y; sw.radius = 95; sw.speed = 0
          end
        end
        if cfg.addCrater and gc.groundCraters then
          for _, cr in ipairs(gc.groundCraters) do
            cr.life = cr.maxLife * 0.85
          end
        end
      end
    end
  elseif scene == "v1_boss2_monolith" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.facing = 1
      p.orbitalAngle = 0
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        b.actionState = "PROPAGATING_SURGE"; b.actionTimer = 32; b.surgeMaxTimer = 41; b.maxActionTimer = 41
        b.x = (p and p.x or 0) + 160; b.y = (p and p.y or 0) - 20; b.facing = -1
        b.hp = math.floor(b.maxHp * 0.48)
        b.enrageBarkSent = true
        qa.applyBoss2RigState(b, scene)
        for i, o in ipairs(b.orbitals or {}) do
          o.hp = o.maxHp; o.dead = false; o.active = true; o.hitFlash = 0; o.orbitalHitCd = 99
          local ang = ((i - 1) / math.max(1, #b.orbitals)) * (math.pi * 2) + 0.9
          o.angle = ang; o.orbitAngle = ang; o.dist = 114
          o.x = b.x + math.cos(ang) * 114
          o.y = b.y + math.sin(ang) * 114
        end
        if b.thermalVents and b.thermalVents[1] then
          b.thermalVents[1].life = 500; b.thermalVents[1].active = true
        end
      end
      for _, tel in ipairs(world.bossTelegraphs or {}) do
        if tel.type == "FALLING_ROCK" then tel.timer = 16
        elseif tel.type == "FISSURE_NODE" then tel.timer = 22 end
      end
    end
  elseif scene == "v1_boss2_monolith_slam" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        b.actionState = "POST_ATTACK_RECOVERY"; b.actionTimer = 20
        b.x = (p and p.x or 0) + 150; b.y = (p and p.y or 0) - 10; b.facing = -1
        b.hp = math.floor(b.maxHp * 0.85); b.phase = 1
        b.impactSkill = "TECTONIC_SLAM"; b.impactTimer = 14; b.impactMaxTimer = 18; b.impactHand = 1
        qa.applyBoss2RigState(b, scene)
        for i, o in ipairs(b.orbitals or {}) do
          o.hp = (i == 2) and math.floor(o.maxHp * 0.40) or o.maxHp
          o.dead = false; o.active = true; o.hitFlash = 0; o.orbitalHitCd = 99
          local ang = ((i - 1) / math.max(1, #b.orbitals)) * (math.pi * 2) + 0.5
          o.angle = ang; o.orbitAngle = ang; o.dist = 114
          o.x = b.x + math.cos(ang) * 114
          o.y = b.y + math.sin(ang) * 114
        end
      end
      for _, tel in ipairs(world.bossTelegraphs or {}) do
        if tel.type == "FALLING_ROCK" then tel.timer = 10
        elseif tel.type == "FISSURE_NODE" then tel.timer = 12 + (tel.nodeIndex or 1) * 6 end
      end
    end
  elseif scene == "v1_boss2_monolith_p3" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        b.actionState = "WINDUP_SLAM"; b.currentSkill = "TECTONIC_SLAM"; b.actionTimer = 14; b.maxActionTimer = 45
        b.aimAngle = math.pi; b.aimLocked = true
        b.x = (p and p.x or 0) + 150; b.y = (p and p.y or 0) - 16; b.facing = -1
        b.hp = math.floor(b.maxHp * 0.18); b.phase = 3
        b.hasTransitionedP2 = true; b.isEnraged = true; b.isPhase3 = true
        b.impactHand = -1
        qa.applyBoss2RigState(b, scene)
        if b.meltTrail then
          for i, tr in ipairs(b.meltTrail) do
            tr.life = 26 + i * 16; tr.maxLife = 78
          end
        end
        for i, o in ipairs(b.orbitals or {}) do
          o.hp = (i == 1) and math.floor(o.maxHp * 0.18) or ((i == 2) and math.floor(o.maxHp * 0.42) or math.floor(o.maxHp * 0.78))
          o.dead = false; o.active = true; o.hitFlash = 0; o.orbitalHitCd = 99
          local ang = ((i - 1) / math.max(1, #b.orbitals)) * (math.pi * 2) + 0.65
          o.angle = ang; o.orbitAngle = ang; o.dist = 114
          o.x = b.x + math.cos(ang) * 114
          o.y = b.y + math.sin(ang) * 114
        end
      end
    end
  elseif scene == "v1_boss2_monolith_idle" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        b.actionState = "CHASE"; b.skillCooldown = 9999; b.chargeCooldown = 9999
        b.x = (p and p.x or 0) + 150; b.y = (p and p.y or 0) - 12; b.facing = -1
        b.hp = math.floor(b.maxHp * 0.92); b.phase = 1
        qa.applyBoss2RigState(b, scene)
        for i, o in ipairs(b.orbitals or {}) do
          o.hp = o.maxHp; o.dead = false; o.active = true; o.hitFlash = 0; o.orbitalHitCd = 99
          local ang = ((i - 1) / math.max(1, #b.orbitals)) * (math.pi * 2) + 0.55
          o.angle = ang; o.orbitAngle = ang; o.dist = 114
          o.x = b.x + math.cos(ang) * 114
          o.y = b.y + math.sin(ang) * 114
        end
      end
    end
  elseif scene == "v1_boss2_monolith_clap" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        b.actionState = "WINDUP_CLAP"; b.currentSkill = "SEISMIC_CLAP"
        b.actionTimer = 18; b.maxActionTimer = 44
        b.x = (p and p.x or 0) + 170; b.y = (p and p.y or 0) - 10; b.facing = -1
        b.aimAngle = math.pi; b.aimLocked = false
        b.hp = math.floor(b.maxHp * 0.45); b.phase = 2
        b.hasTransitionedP2 = true; b.isEnraged = true; b.enrageBarkSent = true
        qa.applyBoss2RigState(b, scene)
        for i, o in ipairs(b.orbitals or {}) do
          o.hp = o.maxHp; o.dead = false; o.active = true; o.hitFlash = 0; o.orbitalHitCd = 99
          local ang = ((i - 1) / math.max(1, #b.orbitals)) * (math.pi * 2) + 0.4
          o.angle = ang; o.orbitAngle = ang; o.dist = 114
          o.x = b.x + math.cos(ang) * 114
          o.y = b.y + math.sin(ang) * 114
        end
      end
      for _, bp in ipairs(world.bossProjectiles or {}) do
        if bp.type == "MONOLITH_ORB" then
          if bp._qaX then bp.x = bp._qaX end
          if bp._qaY then bp.y = bp._qaY end
          bp.vx = 0; bp.vy = 0; bp.life = 180
        end
      end
      for _, pud in ipairs(world.acidPuddles or {}) do
        pud.life = 160
      end
    end
  elseif scene == "v1_boss2_monolith_cataclysm" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        b.actionState = "CHANNELING_CATACLYSM"; b.currentSkill = "CATACLYSM_CORE"
        b.actionTimer = 140; b.maxActionTimer = 210
        b.damageTakenMult = 1.20
        b.cataclysmAngle = 1.05; b.cataclysmDir = 1; b.cataclysmBeams = 2; b.cataclysmLen = 460
        b.cataclysmMeteorTimer = 999; b.cataclysmSfxTimer = 999
        b.x = (p and p.x or 0) + 165; b.y = (p and p.y or 0) - 10; b.facing = -1
        b.hp = math.floor(b.maxHp * 0.18); b.phase = 3
        b.hasTransitionedP2 = true; b.isEnraged = true; b.isPhase3 = true
        b.enrageBarkSent = true; b.phase3BarkSent = true
        qa.applyBoss2RigState(b, scene)
        if b.meltTrail then
          for i, tr in ipairs(b.meltTrail) do
            tr.life = 38 + (i - 1) * 24; tr.maxLife = 78
          end
        end
        for i, o in ipairs(b.orbitals or {}) do
          o.hp = o.maxHp; o.dead = false; o.active = true; o.hitFlash = 0; o.orbitalHitCd = 99
          local ang = ((i - 1) / math.max(1, #b.orbitals)) * (math.pi * 2) + 0.85
          o.angle = ang; o.orbitAngle = ang; o.dist = 114
          o.x = b.x + math.cos(ang) * 114
          o.y = b.y + math.sin(ang) * 114
        end
      end
      for _, tel in ipairs(world.bossTelegraphs or {}) do
        if tel.type == "FALLING_ROCK" then tel.timer = 22 end
      end
    end
  elseif scene == "v1_boss2_monolith_pillars" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        b.actionState = "PROPAGATING_SURGE"; b.actionTimer = 140; b.maxActionTimer = 160; b.surgeMaxTimer = 160
        b.x = (p and p.x or 0) + 150; b.y = (p and p.y or 0) - 12; b.facing = -1
        b.hp = math.floor(b.maxHp * 0.46); b.phase = 2
        b.hasTransitionedP2 = true; b.isEnraged = true; b.enrageBarkSent = true
        b.damageMitigation = 0.60
        qa.applyBoss2RigState(b, scene)
        for i, o in ipairs(b.orbitals or {}) do
          o.hp = o.maxHp; o.dead = false; o.active = true; o.hitFlash = 0; o.orbitalHitCd = 99
          o.fireTimer = 260 + i * 35; o.chargeGlow = (i == 1) and 0.72 or 0
          local ang = ((i - 1) / 4) * (math.pi * 2) + 0.785
          o.angle = ang; o.orbitAngle = ang; o.dist = 114
          o.x = b.x + math.cos(ang) * 114
          o.y = b.y + math.sin(ang) * 114
        end
        for i, pil in ipairs(b.pillars or {}) do
          pil.life = 900; pil.riseProg = 1.0; pil.resonateTimer = (i <= 2) and 140 or 0
        end
        if b.thermalVents and b.thermalVents[1] then
          b.thermalVents[1].life = 900; b.thermalVents[1].active = true
        end
      end
    end
  elseif scene == "v1_boss2_monolith_stagger" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        b.actionState = "PILLAR_STAGGER"; b.actionTimer = 140; b.maxActionTimer = 160
        b.damageTakenMult = 1.25; b.damageMitigation = 0
        b.x = (p and p.x or 0) + 145; b.y = (p and p.y or 0) - 10; b.facing = -1
        b.hp = math.floor(b.maxHp * 0.42); b.phase = 2
        b.hasTransitionedP2 = true; b.isEnraged = true; b.enrageBarkSent = true
        qa.applyBoss2RigState(b, scene)
      end
      for _, eb in ipairs(world.enemyBullets or {}) do
        if eb.fromPillarShard then
          if eb._qaX then eb.x = eb._qaX end
          if eb._qaY then eb.y = eb._qaY end
          eb.vx = 0; eb.vy = 0; eb.life = 300
        end
      end
    end
  elseif scene == "v1_boss2_monolith_slags" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        b.actionState = "CHASE"; b.skillCooldown = 9999; b.slagSummonTimer = 9999
        b.x = (p and p.x or 0) + 165; b.y = (p and p.y or 0) - 16; b.facing = -1
        b.hp = math.floor(b.maxHp * 0.35); b.phase = 2
        b.hasTransitionedP2 = true; b.isEnraged = true; b.enrageBarkSent = true
        b.damageMitigation = 0.30
        qa.applyBoss2RigState(b, scene)
        for i, o in ipairs(b.orbitals or {}) do
          o.hp = o.maxHp; o.dead = false; o.active = true; o.hitFlash = 0; o.orbitalHitCd = 99; o.fireTimer = 9999; o.chargeGlow = 0
          local ang = (i == 1) and -1.85 or 1.35
          o.angle = ang; o.orbitAngle = ang; o.dist = 114
          o.x = b.x + math.cos(ang) * 114
          o.y = b.y + math.sin(ang) * 114
        end
        for _, pil in ipairs(b.pillars or {}) do
          pil.life = 900; pil.riseProg = 1.0; pil.resonateTimer = 0
        end
      end
      for _, pud in ipairs(world.acidPuddles or {}) do
        pud.life = 300
      end
      for _, m in ipairs(world.enemies or {}) do
        if m.baseType == "MAGMA_SLAG" then
          if m._qaX then m.x = m._qaX end
          if m._qaY then m.y = m._qaY end
          m.hp = m.maxHp; m.dead = false; m.emergeTimer = 0
          if m.slagState == "IGNITE" then
            m.slagFuse = 138; m.slagFuseMax = 165
          end
        end
      end
    end
  elseif BOSS3_INTRO_SCENES[scene] then
    local cfg = BOSS3_INTRO_SCENES[scene]
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      world.waveAnnouncement = nil
      local b = world.currentBoss
      if b and p then
        applyBoss3IntroQaState(b, cfg, p)
      end
    end
  elseif scene == "v1_boss4_intro" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = 185; p.y = 140; p.vx = 0; p.vy = 0; p.facing = -1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      world.waveAnnouncement = nil
      local b = world.currentBoss
      if b then
        b.x = 0; b.y = 0; b.arenaCenterX = 0; b.arenaCenterY = 0
        b.actionState = "SPAWN_INTRO"; b.introDuration = 560; b.introTimer = 560 * (1 - 0.72)
        b.introAnimFrame = 45; b.isTargetable = false
        b.hasTriggeredTitle = true; b.titleTimer = 115; b.titleMaxTimer = 210
      end
    end
  elseif BOSS3_DEATH_SCENES[scene] then
    local cfg = BOSS3_DEATH_SCENES[scene]
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      world.waveAnnouncement = nil
      local b = world.currentBoss
      if b then
        b.x = 60; b.y = -10; b.facing = 1
        b.diedOnThrone = true; b.isThronePhase = true
        b.throneX = b.x; b.throneY = b.y
        b.hp = 0; b.actionState = "DEATH_COLLAPSE"
        b.deathMaxTimer = 360; b.deathTimer = 360 * (1 - cfg.progress)
        b.deathProgress = cfg.progress; b.defeatProgress = cfg.progress
        b.deathSeed = 1337; b.deathLanternAngles = { 0.2, 2.3, 4.4 }
        b.lanterns = {}; b.isEnraged = true; b.isPhase3 = true
        b.walkPhase = 0; b.moveSpeedNorm = 0; b.jawDrop = 0; b.jawTarget = 0; b.scytheAngle = 0
        b.isTargetable = false; b.isVulnerable = false; b.titleTimer = 0
      end
    end
  elseif scene == "v1_boss3_reaper_p1" or scene == "v1_boss3_reaper_p2" or scene == "v1_boss3_reaper_vuln"
    or scene == "v1_boss3_walk_p1_contact" or scene == "v1_boss3_walk_p1_passing"
    or scene == "v1_boss3_walk_p2_stride" or scene == "v1_boss3_walk_p3_dual" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b and p then
        local isWalk = (scene == "v1_boss3_walk_p1_contact" or scene == "v1_boss3_walk_p1_passing"
          or scene == "v1_boss3_walk_p2_stride" or scene == "v1_boss3_walk_p3_dual")
        local isP2 = (scene == "v1_boss3_reaper_p2" or scene == "v1_boss3_walk_p2_stride" or scene == "v1_boss3_walk_p3_dual")
        local isP3 = (scene == "v1_boss3_walk_p3_dual")
        local isVuln = (scene == "v1_boss3_reaper_vuln")
        local isPortrait = love.graphics.getHeight() > love.graphics.getWidth()
        b.x = isPortrait and (p.x + 16) or (p.x + 225)
        b.y = isPortrait and (p.y - 160) or (p.y - 8)
        b.facing = -1
        b.actionState = isVuln and "RECOVERY" or (isWalk and "CHASE" or "IDLE"); b.recoveryTimer = isVuln and 120 or 0; b.titleTimer = 0
        b.isEnraged = isP2; b.hasEnraged = isP2; b.isPhase3 = isP3; b.hasDualScythes = isP3
        b.isVulnerable = isVuln; b.collapseProgress = isVuln and 0.85 or 0
        b.scytheAngle = 0; b.scytheTargetAngle = 0; b.prevScytheAngle = 0; b.crankAngle = 0
        b.wingSpan = isVuln and 0.38 or (isP3 and 1.05 or (isP2 and 1.00 or 0.90)); b.wingTargetSpan = b.wingSpan; b.wingFlap = 0
        b.floatBob = 0; b.walkPhase = 0; b.moveSpeedNorm = 0; b.walkFwdNorm = 0; b.walkVertNorm = 0; b.jawDrop = isVuln and 0.14 or 0; b.jawTarget = b.jawDrop
        b.tilt = 0; b.tiltTarget = 0; b.orbitalHitCd = 99
        if isWalk then
          b.moveSpeedNorm = 1.0
          b.walkFwdNorm = 1.0
          b.walkVertNorm = 0.0
          b.clothWavePhase = 0.42
          if b.stepPuffs then
            for pi = 1, #b.stepPuffs do b.stepPuffs[pi].active = false; b.stepPuffs[pi].life = 0 end
          end
          if scene == "v1_boss3_walk_p1_contact" then
            b.facing = -1; b.walkPhase = 0.12
            if b.stepPuffs and b.stepPuffs[1] then
              local pf = b.stepPuffs[1]
              pf.active = true; pf.x = b.x + (5.2) * 1.80; pf.y = b.y + 73.0 * 1.80
              pf.life = 15; pf.maxLife = 22; pf.side = 1; pf.scale = 1.05; pf.dark = false
            end
          elseif scene == "v1_boss3_walk_p1_passing" then
            b.facing = 1; b.walkPhase = 1.95
            b.x = isPortrait and (p.x - 16) or (p.x - 210)
          elseif scene == "v1_boss3_walk_p2_stride" then
            b.facing = -1; b.walkPhase = 3.25
            if b.stepPuffs and b.stepPuffs[1] then
              local pf = b.stepPuffs[1]
              pf.active = true; pf.x = b.x - (18.2) * 1.80; pf.y = b.y + 73.0 * 1.80
              pf.life = 15; pf.maxLife = 22; pf.side = -1; pf.scale = 1.15; pf.dark = true
            end
            -- Nós determinísticos atrás do boss (facing=-1 -> atrás é +X) p/ validar fitas e rastro ocular rubi
            b.ghostTrail = {
              { x = b.x + 88, y = b.y + 6, facing = -1, life = 6,  alpha = 0.12, enraged = true },
              { x = b.x + 62, y = b.y + 4, facing = -1, life = 10, alpha = 0.20, enraged = true },
              { x = b.x + 38, y = b.y + 2, facing = -1, life = 14, alpha = 0.28, enraged = true },
              { x = b.x + 14, y = b.y,     facing = -1, life = 18, alpha = 0.35, enraged = true },
            }
            local eyeY = b.y - 37.0 * 1.80
            b.eyeTrails = {
              { x = b.x + 66, y = eyeY + 2, facing = -1, life = 5,  maxLife = 14 },
              { x = b.x + 44, y = eyeY + 1, facing = -1, life = 8,  maxLife = 14 },
              { x = b.x + 22, y = eyeY,     facing = -1, life = 11, maxLife = 14 },
              { x = b.x + 2,  y = eyeY,     facing = -1, life = 14, maxLife = 14 },
            }
          elseif scene == "v1_boss3_walk_p3_dual" then
            b.facing = -1; b.walkPhase = 4.95
          end
        end
        for i, l in ipairs(b.lanterns or {}) do
          local ang = 0.35 + ((i - 1) / math.max(1, #b.lanterns)) * (math.pi * 2)
          l.orbitAngle = ang; l.angle = ang; l.dist = 168; l.sway = 0; l.orbitalHitCd = 99
          l.x = b.x + math.cos(ang) * 168
          l.y = b.y + 34 + math.sin(ang) * 168 * 0.42
        end
      end
    end
  elseif BOSS3_ATTACK_SCENES[scene] then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.bossIFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b and p then
        applyBoss3AttackQaState(scene, world, b, p, deps.bossHazards)
      end
    end
  elseif BOSS3_THRONE_SCENES[scene] then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.bossIFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      world.waveAnnouncement = nil
      local b = world.currentBoss
      if b and p then
        applyBoss3ThroneQaState(scene, world, b, p, deps.bossHazards)
      end
    end
  elseif scene == "v1_boss3_reaper" then
    -- Freeze pose/effects to match HTML5 capture_original.mjs (isPaused=true snapshot) while running live FPS
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b and p then
        local isPortrait = love.graphics.getHeight() > love.graphics.getWidth()
        b.x = isPortrait and (p.x + 16) or (p.x + 225)
        b.y = isPortrait and (p.y - 160) or (p.y - 8)
        b.facing = -1
        b.actionState = "DEATH_TOLL_ACTIVE"; b.titleTimer = 0
        b.hasEnraged = true; b.isEnraged = true; b.isPhase3 = true; b.hasDualScythes = true
        b.enrageBarkSent = true; b.phase3BarkSent = true
        b.scytheAngle = 0; b.scytheTargetAngle = 0; b.prevScytheAngle = 0; b.crankAngle = 0
        b.wingSpan = 1.05; b.wingTargetSpan = 1.05; b.wingFlap = 0
        b.floatBob = 0; b.walkPhase = 0; b.moveSpeedNorm = 0; b.jawDrop = 0; b.jawTarget = 0; b.tilt = 0; b.tiltTarget = 0
        b.ghostTrail = {}; b.orbitalHitCd = 99
        for i, l in ipairs(b.lanterns or {}) do
          local ang = 0.35 + ((i - 1) / math.max(1, #b.lanterns)) * (math.pi * 2)
          l.orbitAngle = ang; l.angle = ang; l.dist = 168; l.sway = 0; l.orbitalHitCd = 99
          l.x = b.x + math.cos(ang) * 168
          l.y = b.y + 34 + math.sin(ang) * 168 * 0.42
        end
        b.deathToll = { chimesLeft = 1, nextChimeTimer = 40, rings = { { x = b.x, y = b.y, r = 165, maxR = 680, safeOffset = 0.6 } } }
        b.soulWells = { { x = p.x - 90, y = p.y + 65, radius = 44, fuse = 25, maxFuse = 44, detonated = false } }
      end
      if world.bossProjectiles and world.bossProjectiles[1] and p then
        local bp = world.bossProjectiles[1]
        bp.x = p.x - 60; bp.y = p.y - 90; bp.vx = 0; bp.vy = 0; bp.angle = 0.8; bp.life = 90
      end
    end
  elseif scene == "v1_boss1_combat" then
    input.x = math.cos(frame * 0.04) * 0.45
    input.y = math.sin(frame * 0.04) * 0.45
    if p then p.iFrames = 999999; p.hp = p.maxHp end
  elseif scene == "v1_boss1_mist_combat" then
    input.x = 0; input.y = 0
    if p then
      p.x = 0; p.y = 34; p.vx = 0; p.vy = 0; p.facing = 1
      p.iFrames = 999999; p.hp = p.maxHp
    end
    if world then
      if barks and barks.clear then barks.clear(world) end
      world.waveAnnouncement = nil
      local b = world.currentBoss
      if b and p then
        local ang = math.pi * 0.88
        local ca, sa = math.cos(ang), math.sin(ang)
        b.x = p.x + 88; b.y = p.y - 34; b.facing = -1
        b.actionState = "MIST_DASH"; b.mistState = "DASHING"; b.isTargetable = false
        b.mistAngle = ang
        b.mistDashDuration = 28; b.actionTimer = 14.5; b.mistDashProgress = 0.48; b.mistSpeedFrac = 1.08
        b.afterimageAcc = 0; b.mistParticleAcc = 0; b.dashHitDone = true
        b.isEnraged = true; b.hasEnraged = true; b.titleTimer = 0
        local trail = b._qaMistTrail
        if trail then
          for i = 1, 6 do
            local node = trail[i]
            local dist = i * 24
            node.x = b.x - ca * dist
            node.y = b.y - sa * dist
            node.facing = -1
            node.angle = ang
            node.speedFrac = 1.08 - (i - 1) * 0.07
            node.isEnraged = true
            node.life = 17 - i * 2
            node.maxLife = 16
          end
          b.afterimages = trail
          b.afterImages = trail
        end
        local cage = b.crimsonCage
        if cage then
          cage.x = p.x; cage.y = p.y
          cage.radius = 152; cage.minRadius = 128
          cage.life = 52; cage.maxLife = 92
          cage.gapAngle = -0.35; cage.gapHalf = 0.64
          cage.rotSpeed = 0.012; cage.batCount = 14; cage.hitCd = 0
        end
      end
    end
  elseif scene == "v1_boss5_apophis" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = -112; p.y = 66; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        local apophisMod = require("src.entities.bosses.apophis")
        b.actionState = "ACID_BILE_BARRAGE"; b.actionTimer = 28; b.maxActionTimer = 38
        b.bileShotCd = 99; b.bileFired = 5
        b.x = 68; b.y = 14; b.facing = -1; b.jawOpen = 0.90; b.morphProgress = 0.0; b.sensoryPulse = 0.88
        b.hp = math.floor(b.maxHp * 0.78); b.titleTimer = 0
        b.craterA.open = 0; b.craterA.targetOpen = 0
        b.craterB.open = 0; b.craterB.targetOpen = 0
        apophisMod.seedBodyBehindHead(b, 70)
      end
      for _, tel in ipairs(world.bossTelegraphs or {}) do
        if tel.type == "SAND_BOIL_BREACH" then tel.timer = 13; tel.locked = true end
      end
      if world.bossProjectiles then
        if world.bossProjectiles[1] then world.bossProjectiles[1].life = 22 end
        if world.bossProjectiles[2] then world.bossProjectiles[2].life = 16 end
      end
      for _, pud in ipairs(world.acidPuddles or {}) do pud.life = 210 end
    end
  elseif scene == "v1_boss5_apophis_p2" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = -4; p.y = 58; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        local apophisMod = require("src.entities.bosses.apophis")
        b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0; b.hitFlash = 0
        b.hp = math.floor(b.maxHp * 0.42); b.titleTimer = 0
        b.actionState = "DUNE_LEAP"; b.actionTimer = 7; b.maxActionTimer = 46
        b.isTargetable = true; b.isSubmerged = false; b.jawOpen = 0.0
        b.leapStartX, b.leapStartY = -178, 38; b.leapLandX, b.leapLandY = 162, 186; b.leapCurveSide = 1
        apophisMod.resetCraterState(b.craterA, -178, 56, 68, 28, 0.34, 0.0, 0.0, 14, 34)
        b.craterA.collapseVel = 0.62
        apophisMod.resetCraterState(b.craterB, 162, 204, 72, 29, 0.92, 1.0, 0.90, 48, 76)
        b.craterB.collapseVel = 0.0
        apophisMod.applyLeapArcPose(b, b.leapStartX, b.leapStartY, b.leapLandX, b.leapLandY, apophisMod.evalLeapProg(0.85), 140)
      end
      for _, tel in ipairs(world.bossTelegraphs or {}) do
        if tel.type == "SAND_LEAP_LAND" then
          tel.timer = 7; tel.startX = -178; tel.startY = 48; tel.x = 162; tel.y = 196
        end
      end
      world.bossShockwaves = {}
      world.damageTexts = {}
      for _, pud in ipairs(world.acidPuddles or {}) do pud.life = 230 end
    end
  elseif scene == "v1_boss5_apophis_quicksand" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = -88; p.y = 52; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        local apophisMod = require("src.entities.bosses.apophis")
        b.actionState = "QUICKSAND_MAW"; b.actionTimer = 84; b.maxActionTimer = 189
        b.quicksandStartHp = b.maxHp; b.quicksandBreakThreshold = math.floor(b.maxHp * 0.08 + 0.5)
        b.hp = math.floor(b.maxHp * 0.9488) -- shows ~64% break progress consistently
        b.x = 62; b.y = 16; b.facing = -1; b.angle = math.pi; b.jawOpen = 0.95; b.morphProgress = 0.0
        b.titleTimer = 0; b.isTargetable = true; b.isSubmerged = false
        b.craterA.open = 0; b.craterA.targetOpen = 0; b.craterB.open = 0; b.craterB.targetOpen = 0
        apophisMod.seedBodyBehindHead(b, 38)
        b.quicksandMaw = {
          active = true, x = b.x - 18, y = b.y + 8,
          radius = 250, biteRadius = 95,
          timer = 84, maxTimer = 189,
          progress = 0.56, breakProgress = 0.64,
          isPhase2 = false, windup = false,
        }
      end
      for _, en in ipairs(world.enemies or {}) do
        if en and en.isApophisBrood and not en.dead then
          en.scale = 0.85
          if en.x < 0 then
            en.stalkerState = "EXPOSED"; en.stalkerTimer = 150; en.dashState = "chase"; en.isTargetable = true
          else
            en.stalkerState = "EMERGE_WINDUP"; en.stalkerTimer = 14; en.stalkerWindupMax = 36
            en.dashState = "aim"; en.dashAngle = -2.4; en.isTargetable = false
            en.x = 88; en.y = 122
            if en.burrowTrail then
              for ti = 1, #en.burrowTrail do
                en.burrowTrail[ti].life = 30 + ti * 5
              end
            end
          end
        end
      end
      if world.bossProjectiles then
        local qsPos = {
          { 118, -26 }, { 14, -88 }, { -48, 112 }, { 156, 78 },
          { -34, -18 }, { 126, 24 }, { 32, 116 },
        }
        for pi = 1, #qsPos do
          local bp = world.bossProjectiles[pi]
          if bp then
            bp.x = qsPos[pi][1]; bp.y = qsPos[pi][2]; bp.life = 120
          end
        end
      end
    end
  elseif scene == "v1_boss5_apophis_cataclysm" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = -82; p.y = 74; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        local apophisRenderer = require("src.render.bosses.apophisRenderer")
        b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
        b.hp = math.floor(b.maxHp * 0.38); b.titleTimer = 0; b.hitFlash = 0
        b.x = 68; b.y = 92; b.facing = -1
        b.actionState = "CATACLYSM_BREACH_STRIKE"; b.actionTimer = 14; b.maxActionTimer = 26
        b.isTargetable = true; b.isSubmerged = false; b.jawOpen = 0.94; b.hoodFlare = 1.22
        b.isCataclysmActive = true
        b.desertCataclysm = {
          active = true, cx = 0, cy = 84, radius = 400,
          alpha = 1.0, stormPhase = 0.8 + frame * 0.03, tickTimer = 0, isPhase2 = true,
        }
        b.cataclysmBoltTimer = 11; b.cataclysmBoltMax = 14
        b.cataclysmBoltX = -72; b.cataclysmBoltY = 104; b.cataclysmBoltSeed = 3
        b.craterA.x = b.x; b.craterA.y = b.y + 42; b.craterA.rx = 76; b.craterA.ry = 30; b.craterA.open = 1.0; b.craterA.targetOpen = 1.0
        b.craterB.open = 0.0; b.craterB.targetOpen = 0.0
        apophisRenderer.buildPoseChain(b.segments, "breach_upright", { x = b.x, y = b.y - 26, facing = -1, phase = 0.25 })
      end
      for _, tel in ipairs(world.bossTelegraphs or {}) do
        if tel.type == "SAND_BOIL_BREACH" then tel.timer = 12; tel.locked = true; tel.radius = 94 end
      end
      if world.bossProjectiles then
        local catPos = { { 14, 48, -2.4 }, { 144, 114, 0.3 }, { 44, 174, 1.9 } }
        for pi = 1, #catPos do
          local bp = world.bossProjectiles[pi]
          if bp then
            bp.x = catPos[pi][1]; bp.y = catPos[pi][2]; bp.angle = catPos[pi][3]; bp.life = 120
          end
        end
      end
      for _, pud in ipairs(world.acidPuddles or {}) do pud.life = 230 end
    end
  elseif scene == "v1_boss5_apophis_death_agony" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = -126; p.y = 74; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        local apophisMod = require("src.entities.bosses.apophis")
        local arMod = require("src.render.bosses.apophisRenderer")
        local mats = require("src.render.bosses.apophisMaterials")
        b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
        b.hp = 0; b.actionState = "DEATH_COLLAPSE"; b.isTargetable = false; b.isSubmerged = false
        b.deathMaxTimer = 390; b.deathTimer = 335; b.deathProgress = 0.141; b.defeatProgress = 0.141
        b.deathAct = 1; b.deathCascadeSeg = 0
        b.x = 44; b.y = 26; b.facing = -1; b.jawOpen = 1.0; b.hoodFlare = 1.30; b.sensoryPulse = 0.85; b.titleTimer = 0
        b.deathAnchorX = 44; b.deathAnchorY = 26
        b.deathStorm = { active = true, intensity = 0.16, wallProgress = 0.0, ashBlend = 0.0, lightningFrac = 0.0, windAngle = -0.22, seed = 101 }
        b.craterA.open = 0; b.craterA.targetOpen = 0
        b.craterB.open = 0; b.craterB.targetOpen = 0
        apophisMod.seedBodyBehindHead(b, 0)
        if b.segments then
          for i = 1, 16 do
            if b.segments[i] then
              b.segments[i].z = (i <= 10) and mats.lerp(104, 0, ((i - 1) / 9) ^ 0.90) or 0
              b.segments[i].submerged = false
            end
          end
          arMod.BODY_PARTS.recomputeProjectedChain(b.segments)
        end
      end
      if deps.cam and deps.cam.cinematic then
        deps.cam.cinematic.isCinematic = true
        deps.cam.cinematic.returningToPlayer = false
        deps.cam.cinematic.letterboxProgress = 1.0
      end
    end
  elseif scene == "v1_boss5_apophis_death" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = -112; p.y = 82; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        local apophisMod = require("src.entities.bosses.apophis")
        local arMod = require("src.render.bosses.apophisRenderer")
        b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
        b.hp = 0; b.actionState = "DEATH_COLLAPSE"; b.isTargetable = false; b.isSubmerged = false
        b.deathMaxTimer = 390; b.deathTimer = 203; b.deathProgress = 0.48; b.defeatProgress = 0.48; b.deathAct = 2; b.deathCascadeSeg = 14
        b.x = 36; b.y = 36; b.facing = -1; b.jawOpen = 0.42; b.hoodFlare = 1.02; b.titleTimer = 0
        b.deathAnchorX = b.x; b.deathAnchorY = b.y
        b.deathStorm = { active = true, intensity = 0.52, wallProgress = 0.14, ashBlend = 0, lightningFrac = 0, windAngle = -0.22, seed = 101 }
        b.craterA.open = 0; b.craterA.targetOpen = 0
        b.craterB.open = 0; b.craterB.targetOpen = 0
        apophisMod.seedBodyBehindHead(b, 0)
        for i = 1, 16 do
          local s = b.segments and b.segments[i]
          if s then s.z = 0; s.submerged = false end
        end
        if b.segments then arMod.BODY_PARTS.recomputeProjectedChain(b.segments) end
      end
      if world.bossShockwaves and world.bossShockwaves[1] then
        world.bossShockwaves[1].radius = 118
      end
    end
  elseif scene == "v1_boss5_apophis_death_storm" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = -90; p.y = 56; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      world._canSkipBoss5Death = true
      local b = world.currentBoss
      if b then
        local apophisMod = require("src.entities.bosses.apophis")
        local arMod = require("src.render.bosses.apophisRenderer")
        b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
        b.hp = 0; b.actionState = "DEATH_COLLAPSE"; b.isTargetable = false; b.isSubmerged = false
        b.deathMaxTimer = 390; b.deathTimer = 144; b.deathProgress = 0.63; b.defeatProgress = 0.63; b.deathAct = 3; b.deathCascadeSeg = 16
        b.x = 40; b.y = 30; b.facing = -1; b.jawOpen = 0.20; b.hoodFlare = 0.88; b.titleTimer = 0
        b.deathAnchorX = b.x; b.deathAnchorY = b.y
        b.deathStorm = { active = true, intensity = 0.96, wallProgress = 0.64, ashBlend = 0.55, lightningFrac = 0.72, windAngle = -0.22, seed = 101 }
        b.craterA.open = 0; b.craterA.targetOpen = 0
        b.craterB.open = 0; b.craterB.targetOpen = 0
        apophisMod.seedBodyBehindHead(b, 0)
        for i = 1, 16 do
          local s = b.segments and b.segments[i]
          if s then s.z = -10; s.submerged = false end
        end
        if b.segments then arMod.BODY_PARTS.recomputeProjectedChain(b.segments) end
      end
      if deps.cam and deps.cam.cinematic then
        deps.cam.cinematic.isCinematic = true
        deps.cam.cinematic.returningToPlayer = false
        deps.cam.cinematic.letterboxProgress = 1.0
      end
    end
  elseif scene == "v1_boss5_apophis_death_reveal" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if world.boss5PostDeathStorm then
        world.boss5PostDeathStorm.timer = 26
      end
      if world.activeBark then
        world.activeBark.timer = 2.6
      end
      if world.chests and world.chests[1] then
        world.chests[1].isResting = true
        world.chests[1].z = 0
        world.chests[1].vz = 0
      end
    end
    if deps.cam and deps.cam.cinematic then
      deps.cam.cinematic.isCinematic = false
      deps.cam.cinematic.returningToPlayer = false
      deps.cam.cinematic.letterboxProgress = 0
    end
  elseif scene == "v1_boss5_apophis_banner" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = -110; p.y = 88; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      world.waveAnnouncement = nil
      local b = world.currentBoss
      if b then
        b.x = 58; b.y = 32; b.facing = -1
        b.actionState = "SPAWN_INTRO"; b.introDuration = 360; b.introTimer = 360 * (1 - 0.70)
        b.introAnimFrame = 45; b.isTargetable = false; b.isSubmerged = false
        b.hasTriggeredTitle = true; b.titleTimer = 105; b.titleMaxTimer = 180
      end
    end
  elseif scene == "v1_boss5_apophis_cinematic" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = -115; p.y = 76; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        local apophisMod = require("src.entities.bosses.apophis")
        b.x = 36; b.y = 16; b.facing = -1; b.actionState = "CHASE"; b.phase = 1
        b.hp = math.floor(b.maxHp * 0.46); b.isTargetable = true; b.isSubmerged = false
        b.titleTimer = 0; b.jawOpen = 0.85; b.hoodFlare = 1.20; b.morphProgress = 0.55; b.transformationProgress = 0.55
        apophisMod.seedBodyBehindHead(b, 34)
        b._ecdiseBaseCaptured = false
        apophisMod.applyEcdiseCinematicPose(b, 82 / 165, 0.55, 45)
        if world.phaseCinematic then
          world.phaseCinematic.elapsed = 82; world.phaseCinematic.morphProgress = 0.55
          b.phaseCinematic = world.phaseCinematic
        end
      end
    end
  elseif scene == "v1_boss5_apophis_submerged" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = -76; p.y = 36; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      local b = world.currentBoss
      if b then
        b.actionState = "BURROW_CHASE"; b.actionTimer = 36; b.maxActionTimer = 48
        b.isSubmerged = true; b.isTargetable = false; b.isEnraged = false; b.phase = 1
        b.hp = math.floor(b.maxHp * 0.78); b.titleTimer = 0; b.x = 68; b.y = 22; b.facing = -1
        b.angle = math.pi - 0.14
        if not b.crestTrail or #b.crestTrail < 26 then
          b.crestTrail = {}
          for k = 1, 26 do b.crestTrail[k] = { x = 0, y = 0, r = 24, ang = 0, age = 0 } end
        end
        for k = 1, 22 do
          local u = (k - 1) / 21
          local back = (22 - k) * 12
          local node = b.crestTrail[k]
          node.x = b.x + back
          node.y = b.y + math.sin(u * math.pi * 1.9) * 34 + (1 - u) * 12
          node.r = 16 + u * 30
          node.ang = math.pi - 0.14
          node.age = (22 - k) * 2.0
        end
        b.crestTrailCount = 22
      end
      if world.activeBark then world.activeBark.timer = 2.6 end
    end
  elseif scene == "v1_boss5_apophis_exposed" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = -88; p.y = 38; p.vx = 0; p.vy = 0; p.facing = 1
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      local b = world.currentBoss
      if b then
        local apophisMod = require("src.entities.bosses.apophis")
        b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
        b.hp = math.floor(b.maxHp * 0.38); b.titleTimer = 0
        b.actionState = "STAGGERED_EXPOSED"; b.actionTimer = 140; b.maxActionTimer = 210
        b.isTargetable = true; b.isSubmerged = false; b.isExposed = true; b.damageTakenMult = 1.35
        b.x = 58; b.y = 22; b.facing = -1; b.angle = math.pi; b.jawOpen = 0.18; b.hoodFlare = 0.88
        apophisMod.seedBodyBehindHead(b, 6)
      end
      if world.activeBark then world.activeBark.timer = 2.6 end
    end
  elseif scene == "boss5_intro_approach_qa" or scene == "boss5_intro_trail_closeup_qa" or scene == "boss5_intro_breach_qa" or scene == "boss5_live_anim_qa" or scene == "boss5_live_states_qa" or scene == "boss5_tail_whip_qa" or scene == "boss5_eggs_qa" or scene == "boss5_outcrops_qa" or scene == "boss5_ring_qa" or scene == "boss5_coil_dash_qa" or scene == "boss5_leap_f1_qa" or scene == "boss5_flip_fade_qa" or scene == "boss2_pillars_qa" then
    return true
  elseif scene == "v1_boss4_sovereign" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = 185; p.y = 110; p.vx = 0; p.vy = 0; p.orbitalAngle = 0
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        b.x = 0; b.y = 0; b.phase = 2; b.hp = math.floor(b.maxHp * 0.54)
        b.actionState = "CASTING"; b.currentSkill = "VOID_CRUCIFIX"
        b.beamAngle = 0; b.beamDir = 1; b.stateTimer = 110; b.castMax = 145
        b.inversionFlashTimer = 0; b.titleTimer = 0; b.enrageBarkSent = true
        b.eyeAperture = 1.0; b.idleBlend = 0.0; b.tentacleExtension = 1.0
        b.pupilX = 0; b.pupilY = 0; b.nictitatingProgress = 0
        b.anchors = {}; b.activeAnchorsCount = 0; b.damageMitigation = 0
        if b.arenaPattern then b.arenaPattern.elapsed = 0; b.arenaPattern.active = false end
        if b.healingZones and b.healingZones[1] then
          b.healingZones[1].life = 320; b.healingZones[1].maxLife = 420
        end
      end
    end
  elseif scene == "v1_boss4_death" then
    input.x = 0; input.y = 0
    if p then
      p.iFrames = 999999; p.hp = p.maxHp; p.x = 120; p.y = 85; p.vx = 0; p.vy = 0
      for _, wItem in ipairs(p.weapons or {}) do wItem.timer = 0 end
    end
    if world then
      if deps.barks and deps.barks.clear then deps.barks.clear(world) end
      local b = world.currentBoss
      if b then
        b.x = 0; b.y = 0; b.phase = 3; b.hp = 0; b.actionState = "DEATH_COLLAPSE"
        b.defeatMaxTimer = 540; b.defeatTimer = 210; b.defeatProgress = 1 - 210 / 540
        b.victoryBlastDone = true; b.damageMitigation = 0
        b.titleTimer = 0; b.anchors = {}; b.activeAnchorsCount = 0; b.healingZones = {}; b.arenaPattern = nil
        world.bossShockwaves = {}
      end
    end
  end
  return true
end

-- ============================================================================
-- Boss 5 (Apófis) Dynamic Multi-Frame QA Harness (0 new top-level locals)
-- ============================================================================
do
  local lg = love.graphics
  local cos, sin, atan2, floor, min, max = math.cos, math.sin, math.atan2, math.floor, math.min, math.max
  local PI = math.pi

  function qa.clearBoss5LiveCache()
    local c = qa._boss5LiveCache
    if c and c.sheetCanvas then
      c.sheetCanvas:release()
      c.sheetCanvas = nil
    end
    qa._boss5LiveCache = nil
  end

  local function makePanelCam(centerX, centerY, pw, ph, zoom)
    local z = max(0.25, zoom or 0.55)
    local pcam = {
      x = centerX - (pw / z) * 0.5,
      y = centerY - (ph / z) * 0.5,
      viewW = pw,
      viewH = ph,
      zoom = z,
      baseZoom = z,
      camViewW = pw / z,
      camViewH = ph / z,
      screenShake = 0,
      cinematic = {
        isCinematic = false,
        returningToPlayer = false,
        letterboxProgress = 0,
        panX = centerX,
        panY = centerY,
        bossZoom = z,
        returnOffsetX = 0,
        returnOffsetY = 0,
        returnStartZoom = z,
        returnTimer = 0,
        returnDuration = 28,
      },
    }
    function pcam.setZoom(nz)
      pcam.zoom = max(0.25, nz or pcam.baseZoom)
      pcam.camViewW = pcam.viewW / pcam.zoom
      pcam.camViewH = pcam.viewH / pcam.zoom
    end
    function pcam.resetZoom()
      pcam.setZoom(pcam.baseZoom)
    end
    function pcam.followTarget(tx, ty)
      pcam.x = (tx or 0) - pcam.camViewW * 0.5
      pcam.y = (ty or 0) - pcam.camViewH * 0.5
    end
    function pcam.getLatchedRenderOffset()
      return -pcam.x, -pcam.y
    end
    function pcam.applyLatchedWorldTransform()
      lg.push()
      lg.scale(pcam.zoom, pcam.zoom)
      lg.translate(-pcam.x, -pcam.y)
    end
    function pcam.popWorldTransform()
      lg.pop()
    end
    function pcam.triggerShake() end
    function pcam.decayShake() end
    return pcam
  end

  local function formatTelemetry(boss, frameLabel, extraInfo)
    local st = (boss and boss.actionState) or "?"
    local sub = (boss and boss.isSubmerged) and 1 or 0
    local mp = (boss and boss.morphProgress) or 0
    local fac = (boss and boss.facing) or 1
    local ang = (boss and boss.angle) or 0
    local cA = (boss and boss.craterA and boss.craterA.open) or 0
    local cB = (boss and boss.craterB and boss.craterB.open) or 0
    local l1 = string.format("%s %s sub=%d m=%.2f", st, tostring(frameLabel or "f0"), sub, mp)
    local l2 = string.format("fac=%+d a=%+.2f cA=%.2f cB=%.2f", fac, ang, cA, cB)
    if extraInfo and extraInfo ~= "" then
      l2 = l2 .. " " .. extraInfo
    end
    return l1, l2
  end

  local function saveCamState(cam)
    local c = cam.cinematic or {}
    return {
      x = cam.x, y = cam.y,
      viewW = cam.viewW, viewH = cam.viewH,
      zoom = cam.zoom, baseZoom = cam.baseZoom,
      camViewW = cam.camViewW, camViewH = cam.camViewH,
      screenShake = cam.screenShake,
      cinematic = {
        isCinematic = c.isCinematic,
        returningToPlayer = c.returningToPlayer,
        letterboxProgress = c.letterboxProgress,
        panX = c.panX, panY = c.panY,
        bossZoom = c.bossZoom,
        returnOffsetX = c.returnOffsetX, returnOffsetY = c.returnOffsetY,
        returnStartZoom = c.returnStartZoom,
        returnTimer = c.returnTimer, returnDuration = c.returnDuration,
      },
    }
  end

  local function restoreCamState(cam, s)
    cam.x, cam.y = s.x, s.y
    cam.viewW, cam.viewH = s.viewW, s.viewH
    cam.zoom, cam.baseZoom = s.zoom, s.baseZoom
    cam.camViewW, cam.camViewH = s.camViewW, s.camViewH
    cam.screenShake = s.screenShake
    local c = cam.cinematic
    if c and s.cinematic then
      for k, v in pairs(s.cinematic) do c[k] = v end
    end
  end

  function qa.drawBoss5LiveSheet(scene, w, h, deps)
    local vg = require("src.render.vg")
    local theme = require("src.ui.theme")
    local environment = require("src.render.environment")
    local shadowSystem = require("src.render.shadowSystem")
    local graphicsQuality = require("src.core.graphicsQuality")
    local hordeRenderer = require("src.render.hordeRenderer")
    local hazardsRenderer = require("src.render.hazardsRenderer")
    local pickupsRenderer = require("src.render.pickupsRenderer")
    local playerRenderer = require("src.render.playerRenderer")
    local arenaObstacles = require("src.world.arenaObstacles")
    local bossPhaseCinematic = require("src.systems.bossPhaseCinematic")
    local apophis = require("src.entities.bosses.apophis")
    local hud = require("src.ui.hud")

    local cache = qa._boss5LiveCache
    if cache and cache.scene == scene and cache.w == w and cache.h == h and cache.sheetCanvas then
      lg.setColor(1, 1, 1, 1)
      lg.draw(cache.sheetCanvas, 0, 0)
      vg.reset()
      return
    end

    qa.clearBoss5LiveCache()

    local worldMod = deps.worldMod
    local playerMod = deps.playerMod
    local spawner = deps.spawner
    local combat = deps.combat
    local bossHazards = deps.bossHazards
    local globalCam = deps.cam
    local C = theme.C

    local isPortrait = (h > w)
    local isFourPanel = (scene == "boss5_intro_approach_qa" or scene == "boss5_intro_trail_closeup_qa" or scene == "boss5_tail_whip_qa" or scene == "boss5_eggs_qa" or scene == "boss5_outcrops_qa" or scene == "boss5_ring_qa" or scene == "boss5_coil_dash_qa" or scene == "boss5_leap_f1_qa" or scene == "boss5_flip_fade_qa")
    local cols = isFourPanel and 2 or (isPortrait and 2 or 4)
    local rows = isFourPanel and 2 or (isPortrait and 4 or 2)
    local cellW = floor(w / cols)
    local cellH = floor(h / rows)
    local border = 2
    local headerH = isPortrait and 16 or 20
    local footerH = isPortrait and 24 or 28
    local innerW = cellW - border * 2
    local innerH = cellH - border * 2 - headerH - footerH

    local titleFont = theme.font("cinzel", isPortrait and 6.8 or 8.2, 700)
    local footFont = theme.font("outfit", isPortrait and 6.4 or 7.6, 700)
    local subTagFont = theme.font("outfit", isPortrait and 6.4 or 7.4, 700)
    local overlayFont = theme.font("outfit", 10, 700)

    local prevCanvas = lg.getCanvas()
    local prevShader = lg.getShader()
    local prevBlend, prevAlphaMode = lg.getBlendMode()
    local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
    local prevTheme = environment.getTheme()
    local prevCamSnap = saveCamState(globalCam)

    local sheetCanvas = lg.newCanvas(w, h, { msaa = 0, dpiscale = 1 })

    local function createSimContext(heroKey)
      math.randomseed(133742)
      local simW = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
      simW.bossMode = true
      simW.bossIndex = 2
      simW.frameCount = 45
      playerMod.reset(heroKey or "KNIGHT")
      local p = playerMod.player
      p.x, p.y = -120, 60
      p.vx, p.vy = 0, 0
      p.facing = 1
      p.iFrames = 999999
      p.bossIFrames = 999999
      p.hp = p.maxHp
      p.orbitals = 0
      p.auraLvl = 0
      local simCam = makePanelCam(0, 0, innerW, innerH, 0.55)
      local boss = spawner.spawnBoss(simW, p, 5, nil, simCam, combat)
      if simW.enemies then
        for i = #simW.enemies, 1, -1 do
          local en = simW.enemies[i]
          if en and en.isBossBodyNode then
            table.remove(simW.enemies, i)
          end
        end
      end
      boss.x, boss.y, boss.facing = 0, 0, 1
      boss.titleTimer = 0
      apophis.init(boss, simW)
      local gcMod = package.loaded["src.render.groundCracks"] or require("src.render.groundCracks")
      if gcMod and gcMod.clearGroundCraters then gcMod.clearGroundCraters() end
      boss.introAnimFrame = 45
      boss.skillCooldown = 9999
      return simW, p, boss, simCam
    end

    local function forceReadyCombatState(boss, x, y, facing, phase)
      local ph = phase or 1
      boss.actionState = "CHASE"
      boss.actionTimer = 0
      boss.maxActionTimer = 1
      boss.x = x or 0
      boss.y = y or 0
      boss.facing = (facing == -1) and -1 or 1
      boss.phase = ph
      boss.hasTransitionedP2 = (ph == 2)
      boss.isEnraged = (ph == 2)
      boss.morphProgress = (ph == 2) and 1.0 or 0.0
      boss.transformationProgress = boss.morphProgress
      boss.cinematicCompletedPhase = ph
      boss.isSubmerged = false
      boss.isTargetable = true
      boss.isExposed = false
      boss.damageMitigation = 0
      boss.damageTakenMult = 1.0
      boss.skillCooldown = 9999
      boss.quicksandCooldown = 9999
      boss.broodCooldown = 9999
      boss.cataclysmCooldown = 9999
      boss.titleTimer = 0
      boss.angle = (boss.facing == -1) and PI or 0
      boss.jawOpen = (ph == 2) and 0.58 or 0.36
      boss.craterA.open, boss.craterA.targetOpen = 0, 0
      boss.craterB.open, boss.craterB.targetOpen = 0, 0
      boss.quicksandMaw = nil
      boss.desertCataclysm = nil
      boss.isCataclysmActive = false
      apophis.seedBodyBehindHead(boss, 20)
    end

    local function stepParticles(simW)
      local parts = simW and simW.particles
      if not parts then return end
      for i = #parts, 1, -1 do
        local pt = parts[i]
        if pt then
          pt.x = (pt.x or 0) + (pt.vx or 0)
          pt.y = (pt.y or 0) + (pt.vy or 0)
          pt.life = (pt.life or 0) - 1
          if pt.life <= 0 then
            table.remove(parts, i)
          end
        end
      end
    end

    local function stepSim(simW, p, boss, simCam, frames, opts)
      local useCine = opts and opts.usePhaseCinematic
      local onTick = opts and opts.onTick
      local gcMod = package.loaded["src.render.groundCracks"] or require("src.render.groundCracks")
      for i = 1, frames do
        if onTick then onTick(i, simW, p, boss) end
        if boss.actionState == "SPAWN_INTRO" then
          boss.introAnimFrame = (boss.introAnimFrame or 45) + 1
          simW.frameCount = (simW.frameCount or 45) + 0.15
          apophis.update(simW, p, boss, 1.0, combat, bossHazards, nil, simCam)
          bossHazards.update(simW, p, 1.0, combat, nil, simCam)
          bossHazards.syncFollowingTelegraphs(simW)
          if gcMod and gcMod.updateGroundCraters then gcMod.updateGroundCraters(0.15) end
        elseif useCine then
          local activeCine = bossPhaseCinematic.update(simW, p, simCam, 1.0, nil, combat, bossHazards)
          if activeCine then
            simW.frameCount = (simW.frameCount or 45) + 0.15
            bossHazards.update(simW, p, 0.15, combat, nil, simCam)
            if gcMod and gcMod.updateGroundCraters then gcMod.updateGroundCraters(0.15) end
          else
            simW.frameCount = (simW.frameCount or 45) + 1
            apophis.update(simW, p, boss, 1.0, combat, bossHazards, nil, simCam)
            bossHazards.update(simW, p, 1.0, combat, nil, simCam)
            bossHazards.syncFollowingTelegraphs(simW)
            if gcMod and gcMod.updateGroundCraters then gcMod.updateGroundCraters(1.0) end
          end
        else
          simW.frameCount = (simW.frameCount or 45) + 1
          apophis.update(simW, p, boss, 1.0, combat, bossHazards, nil, simCam)
          bossHazards.update(simW, p, 1.0, combat, nil, simCam)
          bossHazards.syncFollowingTelegraphs(simW)
          if gcMod and gcMod.updateGroundCraters then gcMod.updateGroundCraters(1.0) end
        end
        stepParticles(simW)
        p.iFrames = 999999
        p.bossIFrames = 999999
        p.hp = p.maxHp
      end
    end

    local function renderSimIntoCanvas(simW, p, boss, dstX, dstY, pw, ph, centerX, centerY, baseZoom, refW, refH, opts)
      local o = opts or {}
      local zoomScale = min(pw / refW, ph / refH)
      local effZoom = max(0.25, baseZoom * zoomScale)
      local pcam = makePanelCam(centerX, centerY, pw, ph, effZoom)
      local fc = (boss.actionState == "SPAWN_INTRO" and boss.introAnimFrame) or simW.frameCount or 45
      local showHero = (o.showHero ~= false)

      local tmp = lg.newCanvas(pw, ph, { msaa = 0, dpiscale = 1 })
      lg.setScissor()
      lg.setCanvas({ tmp, stencil = true })
      lg.origin()
      lg.clear(0.06, 0.04, 0.02, 1)
      lg.setShader()
      lg.setBlendMode("alpha", "alphamultiply")
      vg.reset()

      -- Pass 1: Arena ground terrain + ground cracks / sand scars (Stage A)
      pcam.applyLatchedWorldTransform()
      environment.render(pcam, fc, p, boss)
      local gcMod = package.loaded["src.render.groundCracks"] or require("src.render.groundCracks")
      if gcMod and gcMod.drawGroundCraters then
        vg.reset()
        gcMod.drawGroundCraters(pcam.x - 120, pcam.x + pcam.camViewW + 120, pcam.y - 120, pcam.y + pcam.camViewH + 120)
      end
      vg.reset()
      pcam.popWorldTransform()

      -- Pass 2: Real silhouette cast shadows when active (High quality)
      if graphicsQuality.getShadowMode() == "silhouette" and shadowSystem.isReady() then
        local okS = pcall(shadowSystem.render, simW, p, pcam, fc, nil)
        if not okS then
          lg.setShader()
          lg.setBlendMode("alpha", "alphamultiply")
        end
        lg.setScissor()
        lg.setCanvas({ tmp, stencil = true })
        lg.origin()
        vg.reset()
      end

      -- Pass 3: Ground hazards, entities (exact main.lua interleaving rule), projectiles, particles
      pcam.applyLatchedWorldTransform()
      vg.reset()
      hazardsRenderer.drawGroundHazards(simW, fc, pcam)
      vg.reset()

      local obsOn = arenaObstacles.isThemeEnabled(simW.arenaTheme)
      local boss5Active = (boss ~= nil and boss.bossId == 5 and not boss.dead)
      local boss2Active = (boss ~= nil and boss.bossId == 2 and not boss.dead)
      if obsOn or boss5Active or boss2Active then
        local drawPFn = function()
          if showHero then
            vg.reset()
            playerRenderer.drawPlayerCharacter(p, p.characterKey or "KNIGHT", fc, simW.bullets, false, false, false, 0, 0)
            vg.reset()
          end
        end
        hordeRenderer.draw(simW, p, pcam, fc, { theme = simW.arenaTheme, drawPlayerFn = drawPFn, playerOnly = not obsOn })
      else
        hordeRenderer.draw(simW, p, pcam, fc)
        if showHero then
          vg.reset()
          playerRenderer.drawPlayerCharacter(p, p.characterKey or "KNIGHT", fc, simW.bullets, false, false, false, 0, 0)
        end
      end
      if showHero and boss5Active then
        require("src.render.bosses.apophisRenderer").drawHeroUnderArchMarker(boss, p, fc)
      end
      vg.reset()

      if o.drawCrosshairAt then
        local cx, cy = o.drawCrosshairAt[1], o.drawCrosshairAt[2]
        vg.setStrokeColor(1.0, 0.88, 0.35, 0.88)
        vg.setLineWidth(1.4 / effZoom)
        vg.beginPath()
        vg.moveTo(cx - 18, cy); vg.lineTo(cx + 18, cy)
        vg.moveTo(cx, cy - 18); vg.lineTo(cx, cy + 18)
        vg.stroke()
        vg.strokeCircle(cx, cy, 9, 16)
        vg.reset()
      end

      hazardsRenderer.drawProjectiles(simW, fc, p)
      vg.reset()
      pickupsRenderer.drawOverlayFX(simW, overlayFont)
      vg.reset()
      pcam.popWorldTransform()

      if boss and not boss.dead and boss.isCataclysmActive then
        local pfxMod = package.loaded["src.render.postfx"]
        if pfxMod and pfxMod.drawSandstormOverlay then
          local cat = boss.desertCataclysm
          local catA = (cat and cat.active) and (cat.alpha or 1) or 0
          local bT = boss.cataclysmBoltTimer or 0
          local bFrac = (bT > 0) and (bT / max(1, boss.cataclysmBoltMax or 14)) or 0
          pfxMod.drawSandstormOverlay(pw, ph, catA, bFrac)
        end
      end

      -- Pass 4: Phase cinematic overlay when active
      if simW.phaseCinematic then
        lg.setCanvas({ tmp, stencil = true })
        lg.origin()
        bossPhaseCinematic.draw(simW, pcam, nil, pw, ph)
        vg.reset()
      end

      -- Optional full-resolution HUD overlay scaled cleanly into tmp
      if o.showHud == true then
        local hudTmp = lg.newCanvas(refW, refH, { msaa = 0, dpiscale = 1 })
        lg.setScissor()
        lg.setCanvas({ hudTmp, stencil = true })
        lg.origin()
        lg.clear(0, 0, 0, 0)
        lg.setShader()
        lg.setBlendMode("alpha", "alphamultiply")
        vg.reset()
        hud.draw(simW, p, refW, refH, {
          hudAlpha = 1.0,
          forceMode = (refH > refW) and "portrait" or "desktop",
          forceSafe = { top = 0, bottom = 0, left = 0, right = 0 },
        })
        vg.reset()
        lg.setScissor()
        lg.setCanvas({ tmp, stencil = true })
        lg.origin()
        lg.setShader()
        lg.setBlendMode("alpha", "alphamultiply")
        lg.setColor(1, 1, 1, 1)
        lg.draw(hudTmp, 0, 0, 0, pw / refW, ph / refH)
        hudTmp:release()
      end

      -- Optional sub-view badge inside tmp
      if o.subTag and o.subTag ~= "" then
        local tw = subTagFont:getWidth(o.subTag) + 10
        local th = isPortrait and 13 or 15
        vg.setFillColor(0.04, 0.03, 0.02, 0.86)
        vg.fillRect(3, 3, tw, th)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.82)
        vg.setLineWidth(1)
        vg.strokeRect(3, 3, tw, th)
        lg.setFont(subTagFont)
        lg.setColor(1.0, 0.90, 0.56, 1)
        lg.print(o.subTag, 8, isPortrait and 4 or 5)
        vg.reset()
      end

      -- Blit tmp onto sheetCanvas and immediately release tmp GPU memory
      lg.setScissor()
      lg.setCanvas({ sheetCanvas, stencil = true })
      lg.origin()
      lg.setShader()
      lg.setBlendMode("alpha", "alphamultiply")
      lg.setColor(1, 1, 1, 1)
      lg.draw(tmp, dstX, dstY)
      tmp:release()
    end

    local function drawCellChrome(idx, title, line1, line2, splitMode)
      local col = (idx - 1) % cols
      local row = floor((idx - 1) / cols)
      local cx = col * cellW
      local cy = row * cellH
      local ix = cx + border
      local iy = cy + border + headerH

      lg.setScissor()
      lg.setCanvas({ sheetCanvas, stencil = true })
      lg.origin()
      lg.setShader()
      lg.setBlendMode("alpha", "alphamultiply")
      vg.reset()

      -- Divider lines between split sub-views
      if splitMode == "tb" then
        local midY = iy + floor(innerH * 0.5)
        lg.setColor(0.86, 0.68, 0.30, 0.72)
        lg.rectangle("fill", ix, midY - 1, innerW, 2)
      elseif splitMode == "lr" then
        local midX = ix + floor(innerW * 0.5)
        lg.setColor(0.86, 0.68, 0.30, 0.72)
        lg.rectangle("fill", midX - 1, iy, 2, innerH)
      end

      -- Header bar
      vg.setFillColor(0.05, 0.035, 0.025, 0.96)
      vg.fillRect(cx + border, cy + border, innerW, headerH)
      lg.setFont(titleFont)
      lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
      lg.printf(title, cx + border + 3, cy + border + (isPortrait and 4 or 5), innerW - 6, "center")

      -- Footer telemetry strip (2 crisp lines)
      local fy = cy + cellH - border - footerH
      vg.setFillColor(0.04, 0.03, 0.02, 0.96)
      vg.fillRect(cx + border, fy, innerW, footerH)
      lg.setFont(footFont)
      lg.setColor(0.95, 0.91, 0.80, 1)
      lg.printf(line1 or "", cx + border + 3, fy + (isPortrait and 2 or 3), innerW - 6, "center")
      lg.setColor(0.58, 0.92, 0.64, 1)
      lg.printf(line2 or "", cx + border + 3, fy + (isPortrait and 12 or 14.5), innerW - 6, "center")

      -- Cell border frame
      vg.setStrokeColor(0.46, 0.34, 0.16, 0.92)
      vg.setLineWidth(1.5)
      vg.strokeRect(cx + 1, cy + 1, cellW - 2, cellH - 2)
      vg.reset()
    end

    local function cellOrigin(idx)
      local col = (idx - 1) % cols
      local row = floor((idx - 1) / cols)
      return col * cellW + border, row * cellH + border + headerH
    end

    local okBake, errBake = xpcall(function()
      hordeRenderer.init()
      environment.setThemeImmediate("SANDWORM")
      environment.clearBloodSplats()

      lg.setScissor()
      lg.setCanvas({ sheetCanvas, stencil = true })
      lg.origin()
      lg.clear(0.05, 0.032, 0.02, 1)

      local topH = floor(innerH * 0.5) - 1
      local botH = innerH - topH - 2
      local leftW = floor(innerW * 0.5) - 1
      local rightW = innerW - leftW - 2

      if scene == "boss5_intro_approach_qa" then
        -- 4 panels preserving exact aspect ratio w/h: f=78 (pan offscreen), f=132 (tracking shot), f=192 (arrival spiral), f=345 (classic tower breach)
        local introMod = require("src.render.bosses.apophisIntro")
        local simW = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
        simW.bossMode = true
        simW.bossIndex = 2
        simW.frameCount = 45
        playerMod.reset("KNIGHT")
        local p = playerMod.player
        p.x, p.y = 0, 0
        p.vx, p.vy = 0, 0
        p.facing = 1
        p.iFrames = 999999
        p.bossIFrames = 999999
        p.hp = p.maxHp
        p.orbitals = 0
        p.auraLvl = 0
        local ang = isPortrait and -1.25 or 0.08
        local ca, sa = math.cos(ang), math.sin(ang)
        local breachX, breachY = p.x + ca * introMod.BREACH_DIST, p.y + sa * introMod.BREACH_DIST
        local startX, startY = p.x + ca * introMod.APPROACH_START_DIST, p.y + sa * introMod.APPROACH_START_DIST
        local boss = spawner.spawnBoss(simW, p, 5, nil, globalCam, combat)
        boss.introPlayerX, boss.introPlayerY = p.x, p.y
        boss.introBreachX, boss.introBreachY = breachX, breachY
        boss.introStartX, boss.introStartY = startX, startY
        boss.introSpawnAngle = ang
        boss.x, boss.y = startX, startY
        boss.facing = (breachX >= p.x) and -1 or 1
        boss.titleTimer = 0
        boss._fromSpawnerInit = true
        apophis.init(boss, simW)
        boss.introAnimFrame = 45
        local gcMod = package.loaded["src.render.groundCracks"] or require("src.render.groundCracks")
        if gcMod and gcMod.clearGroundCraters then gcMod.clearGroundCraters() end

        globalCam.updateDimensions(w, h)
        globalCam.matchIntro.active = false
        globalCam.resetZoom()
        globalCam.cinematic.isCinematic = false
        globalCam.cinematic.returningToPlayer = false
        globalCam.cinematic.letterboxProgress = 0
        globalCam.followTarget(p.x, p.y)

        local aspect = w / h
        local fitW = innerW
        local fitH = floor(fitW / aspect)
        if fitH > innerH then
          fitH = innerH
          fitW = floor(fitH * aspect)
        end
        local padX = floor((innerW - fitW) * 0.5)
        local padY = floor((innerH - fitH) * 0.5)

        local marks = {
          { idx = 1, targetF = 78,  title = isPortrait and "1. PAN OFF (f=78)" or "1. PAN FORA DE TELA (f=78, Ato 0B)", tag = "A0B PAN OUT" },
          { idx = 2, targetF = 132, title = isPortrait and "2. TRACK (f=132)" or "2. TRACKING SHOT (f=132, Ato 0C)", tag = "A0C TRACKING" },
          { idx = 3, targetF = 192, title = isPortrait and "3. ESPIRAL (f=192)" or "3. CHEGADA ~380px (f=192, Ato 1A)", tag = "A1A ESPIRAL" },
          { idx = 4, targetF = 345, title = isPortrait and "4. TORRE (f=345)" or "4. IRRUPCAO CLASSICA (f=345, Ato 2B)", tag = "A2B TORRE" },
        }
        local curF = 0
        for _, m in ipairs(marks) do
          while curF < m.targetF do
            curF = curF + 1
            bossPhaseCinematic.updateSpawnIntro(simW, p, globalCam, 1.0, nil, 45 + curF)
            globalCam.updateBossChoreography(1.0, simW, p, nil)
          end
          local ix, iy = cellOrigin(m.idx)
          local cx = globalCam.x + globalCam.camViewW * 0.5
          local cy = globalCam.y + globalCam.camViewH * 0.5
          local left, right = globalCam.x, globalCam.x + globalCam.camViewW
          local top, bot = globalCam.y, globalCam.y + globalCam.camViewH
          local heroVis = (p.x >= left and p.x <= right and p.y >= top and p.y <= bot)
          local margin = math.max(left - p.x, p.x - right, top - p.y, p.y - bot)
          local showBar = hud.shouldShowBossBar(simW)
          if m.idx == 1 then
            assert(not heroVis, string.format("boss5_intro_approach_qa f=78 hero must be 100%% offscreen (margin=%.1f)", margin))
            assert(not showBar, "boss5_intro_approach_qa f=78 boss bar must be hidden in Act 0")
          elseif m.idx == 2 then
            assert(not showBar, "boss5_intro_approach_qa f=132 boss bar must be hidden in Act 0")
          else
            assert(showBar, string.format("boss5_intro_approach_qa f=%d boss bar must be visible in classic intro", curF))
          end
          local actIdx, classicP, approachP = introMod.getBossActInfo(boss)
          local camDist = math.sqrt((cx - p.x)^2 + (cy - p.y)^2)
          local bossDist = math.sqrt((boss.x - p.x)^2 + (boss.y - p.y)^2)
          local l1 = string.format("f=%d act=%d ap=%.2f cp=%.2f z=%.2f bar=%s", curF, actIdx, approachP, classicP, globalCam.zoom, showBar and "ON" or "OFF")
          local l2 = string.format("camD=%.0f bossD=%.0f hero=%s m=%.0fpx", camDist, bossDist, heroVis and "YES" or "NO", margin)
          renderSimIntoCanvas(simW, p, boss, ix + padX, iy + padY, fitW, fitH, cx, cy, globalCam.zoom, w, h,
            { subTag = m.tag, showHero = true, showHud = true })
          drawCellChrome(m.idx, m.title, l1, l2, nil)
        end

      elseif scene == "boss5_intro_trail_closeup_qa" then
        -- 4 panels validating Phase 2 discreet organic dune trail in close-up across angles and Act 0C -> 1A crossfade
        local introMod = require("src.render.bosses.apophisIntro")
        local function createApproachSim(ang)
          local simW = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
          simW.bossMode = true
          simW.bossIndex = 2
          simW.frameCount = 45
          playerMod.reset("KNIGHT")
          local p = playerMod.player
          p.x, p.y = 0, 0; p.vx, p.vy = 0, 0; p.facing = 1
          p.iFrames = 999999; p.bossIFrames = 999999; p.hp = p.maxHp
          p.orbitals = 0; p.auraLvl = 0
          local ca, sa = math.cos(ang), math.sin(ang)
          local breachX, breachY = ca * introMod.BREACH_DIST, sa * introMod.BREACH_DIST
          local startX, startY = ca * introMod.APPROACH_START_DIST, sa * introMod.APPROACH_START_DIST
          local simCam = makePanelCam(startX, startY, innerW, innerH, 1.0)
          local boss = spawner.spawnBoss(simW, p, 5, nil, simCam, combat)
          boss.introPlayerX, boss.introPlayerY = 0, 0
          boss.introBreachX, boss.introBreachY = breachX, breachY
          boss.introStartX, boss.introStartY = startX, startY
          boss.introSpawnAngle = ang
          boss.x, boss.y = startX, startY
          boss.facing = (breachX >= 0) and -1 or 1
          boss.titleTimer = 0
          boss._fromSpawnerInit = true
          apophis.init(boss, simW)
          boss.introAnimFrame = 45
          local gcMod = package.loaded["src.render.groundCracks"] or require("src.render.groundCracks")
          if gcMod and gcMod.clearGroundCraters then gcMod.clearGroundCraters() end
          return simW, p, boss, simCam
        end
        local function advanceTo(simW, p, boss, simCam, fromF, targetF)
          local cur = fromF
          while cur < targetF do
            cur = cur + 1
            bossPhaseCinematic.updateSpawnIntro(simW, p, simCam, 1.0, nil, 45 + cur)
          end
          return cur
        end

        -- Panel 1: f=76 (Ato 0B, ang=0.08, distant stir close-up)
        do
          local ix, iy = cellOrigin(1)
          local simW, p, boss, simCam = createApproachSim(0.08)
          advanceTo(simW, p, boss, simCam, 0, 76)
          local actIdx, _, ap = introMod.getBossActInfo(boss)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, boss.x + 22, boss.y + 4, isPortrait and 0.85 or 1.45, innerW, innerH,
            { subTag = "A0B STIR f=76", showHero = false })
          drawCellChrome(1, isPortrait and "1. STIR f=76" or "1. DESPERTAR DISCRETO (f=76, ang=0.08)",
            string.format("f=76 act=%d ap=%.2f x=%.0f y=%.0f", actIdx, ap, boss.x, boss.y),
            "ondulacao alongada sem espinhos", nil)
        end

        -- Panel 2: f=132 (Ato 0C, ang=0.08, horizontal full wake close-up)
        do
          local ix, iy = cellOrigin(2)
          local simW, p, boss, simCam = createApproachSim(0.08)
          advanceTo(simW, p, boss, simCam, 0, 132)
          local actIdx, _, ap = introMod.getBossActInfo(boss)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, boss.x + 85, boss.y + 8, isPortrait and 0.62 or 1.15, innerW, innerH,
            { subTag = "A0C HORIZ f=132", showHero = false })
          drawCellChrome(2, isPortrait and "2. HORIZ f=132" or "2. TRILHA HORIZONTAL (f=132, ang=0.08)",
            string.format("f=132 act=%d ap=%.2f x=%.0f y=%.0f", actIdx, ap, boss.x, boss.y),
            "sulco continuo + crista unica", nil)
        end

        -- Panel 3: f=132 (Ato 0C, ang=-1.25, steep diagonal close-up)
        do
          local ix, iy = cellOrigin(3)
          local simW, p, boss, simCam = createApproachSim(-1.25)
          advanceTo(simW, p, boss, simCam, 0, 132)
          local actIdx, _, ap = introMod.getBossActInfo(boss)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, boss.x + 28, boss.y - 82, isPortrait and 0.85 or 1.05, innerW, innerH,
            { subTag = "A0C DIAG f=132", showHero = false })
          drawCellChrome(3, isPortrait and "3. DIAG f=132" or "3. TRILHA DIAGONAL (f=132, ang=-1.25)",
            string.format("f=132 act=%d ap=%.2f x=%.0f y=%.0f", actIdx, ap, boss.x, boss.y),
            "elipses alinhadas a tangente", nil)
        end

        -- Panel 4: Crossfade Ato 0C f=176 | Ato 1A f=190 (top/bottom split)
        do
          local ix, iy = cellOrigin(4)
          local simW, p, boss, simCam = createApproachSim(0.08)
          advanceTo(simW, p, boss, simCam, 0, 176)
          local a0, cp0, ap0 = introMod.getBossActInfo(boss)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, boss.introBreachX + 100, boss.introBreachY + 12, isPortrait and 0.52 or 0.90, innerW, topH,
            { subTag = "A0C->1A f=176", showHero = false })
          advanceTo(simW, p, boss, simCam, 176, 190)
          local a1, cp1, ap1 = introMod.getBossActInfo(boss)
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, boss.introBreachX + 100, boss.introBreachY + 12, isPortrait and 0.52 or 0.90, innerW, botH,
            { subTag = "A1A CRIST f=190", showHero = false })
          drawCellChrome(4, isPortrait and "4. FADE 0C|1A" or "4. CROSSFADE ATO 0C (f=176) | ATO 1A (f=190)",
            string.format("f176 a=%d ap=%.2f cp=%.2f", a0, ap0, cp0),
            string.format("f190 a=%d ap=%.2f cp=%.2f", a1, ap1, cp1), "tb")
        end

      elseif scene == "boss5_intro_breach_qa" then
        -- 8-panel frame-by-frame sand breach polish (Act 1B funnel -> Act 2 eruption -> Act 3A transition)
        local introMod = require("src.render.bosses.apophisIntro")
        local frames = {
          { idx = 1, f = 263, pLbl = "0.23", face =  1, title = isPortrait and "1. FUNIL (0.23)"  or "1. FUNIL DE COLAPSO (p=0.23)",     tag = "A1B p=0.23", sub = "sem domo espetado" },
          { idx = 2, f = 277, pLbl = "0.27", face =  1, title = isPortrait and "2. RUPT (0.27)"   or "2. RUPTURA INICIAL (p=0.27)",      tag = "A2A p=0.27", sub = "broca sem achatar" },
          { idx = 3, f = 288, pLbl = "0.30", face =  1, title = isPortrait and "3. ONDA (0.30)"   or "3. CABECA + ONDA + L3 (p=0.30)",   tag = "A2A p=0.30", sub = "onda terrea sutil" },
          { idx = 4, f = 302, pLbl = "0.34", face =  1, title = isPortrait and "4. CASC (0.34)"   or "4. CURVA-S + CASCATA (p=0.34)",    tag = "A2A p=0.34", sub = "areia nas placas" },
          { idx = 5, f = 320, pLbl = "0.39", face =  1, title = isPortrait and "5. APICE (0.39)"  or "5. PESO + PEDREGULHOS (p=0.39)",   tag = "A2A p=0.39", sub = "sombras no chao" },
          { idx = 6, f = 338, pLbl = "0.44", face = -1, title = isPortrait and "6. TORRE (0.44)"  or "6. TORRE f:-1 + POUSO (p=0.44)",   tag = "A2B p=0.44", sub = "quique + puff" },
          { idx = 7, f = 360, pLbl = "0.50", face =  1, title = isPortrait and "7. ARQUEIO (0.50)" or "7. ARQUEIO COBRA-REI (p=0.50)",   tag = "A2B p=0.50", sub = "assentamento limpo" },
          { idx = 8, f = 382, pLbl = "0.56", face =  1, title = isPortrait and "8. RECUO (0.56)"  or "8. TRANSICAO ATO 3A (p=0.56)",     tag = "A3A p=0.56", sub = "abertura limpa" },
        }
        for _, fr in ipairs(frames) do
          local ix, iy = cellOrigin(fr.idx)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          p.x, p.y = -220 * fr.face, 40
          boss.x, boss.y, boss.facing = 0, 0, fr.face
          apophis.init(boss, simW)
          boss.introAnimFrame = 45
          stepSim(simW, p, boss, simCam, fr.f)
          local actIdx, cp = introMod.getBossActInfo(boss)
          local zView = isPortrait and 0.60 or 0.86
          local cY = (fr.idx == 1) and 48 or -6
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, 0, cY, zView, innerW, innerH,
            { subTag = fr.tag, showHero = false })
          drawCellChrome(fr.idx, fr.title,
            string.format("f=%d act=%d cp=%.2f fac=%+d", fr.f, actIdx, cp, fr.face),
            fr.sub, nil)
        end

      elseif scene == "boss5_live_anim_qa" then
        -- Panel 1: SPAWN_INTRO f=(dur-5) vs CHASE f=(dur+2) (Top/Bottom)
        do
          local ix, iy = cellOrigin(1)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          p.x, p.y = -110, 95
          local fPre = (boss.introDuration or 540) - 5
          stepSim(simW, p, boss, simCam, fPre)
          local l1a, l2a = formatTelemetry(boss, "f" .. tostring(fPre), nil)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, 0, -10, 0.52, 316, 153,
            { subTag = "INTRO f=" .. tostring(fPre), showHero = false, drawCrosshairAt = { 0, 0 } })
          stepSim(simW, p, boss, simCam, 7)
          local l1b, l2b = formatTelemetry(boss, "f" .. tostring(fPre + 7), nil)
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, 0, -10, 0.52, 316, 153,
            { subTag = "CHASE f=" .. tostring(fPre + 7), showHero = false, drawCrosshairAt = { 0, 0 } })
          drawCellChrome(1, isPortrait and "1. INTRO->CHASE" or string.format("1. INTRO f=%d -> CHASE f=%d", fPre, fPre + 7), l1a, l2b, "tb")
        end

        -- Panel 2: Active Orbital CHASE (dist < 64, zero freeze!)
        do
          local ix, iy = cellOrigin(2)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -52, -16, 1, 1)
          boss.orbitDir = 1
          p.x, p.y = 0, 0
          stepSim(simW, p, boss, simCam, 12)
          local bx0, by0 = boss.x, boss.y
          local d0 = math.sqrt(bx0 * bx0 + by0 * by0)
          local l1a = string.format("d0=%.0f orb=%+d fac=%+d a=%+.2f", d0, boss.orbitDir or 1, boss.facing or 1, boss.angle or 0)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, 0, 12, 0.56, 316, 153,
            { subTag = string.format("ORBIT f12 d=%.0f", d0), showHero = true })
          stepSim(simW, p, boss, simCam, 36)
          local d1 = math.sqrt(boss.x * boss.x + boss.y * boss.y)
          local moved = math.sqrt((boss.x - bx0) * (boss.x - bx0) + (boss.y - by0) * (boss.y - by0))
          local l2b = string.format("d1=%.0f mov=%.0f fac=%+d a=%+.2f", d1, moved, boss.facing or 1, boss.angle or 0)
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, 0, 12, 0.56, 316, 153,
            { subTag = string.format("ORBIT f48 dH=%.0f", moved), showHero = true })
          drawCellChrome(2, isPortrait and "2. CHASE ORBIT" or "2. CHASE ORBITAL (dist<64)", l1a, l2b, "tb")
        end

        -- Panel 3: BURROW_CHASE crossing ±π (curved trench + 3-wave crest branch cut)
        do
          local ix, iy = cellOrigin(3)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 138, -28, -1, 1)
          boss.actionState = "BURROW_DIVE"
          boss.actionTimer = 1
          boss.maxActionTimer = 22
          boss.diveX, boss.diveY = 138, -28
          boss.isTargetable = false
          p.x, p.y = -240, 34
          stepSim(simW, p, boss, simCam, 18)
          p.x, p.y = -240, 14
          stepSim(simW, p, boss, simCam, 16)
          local l1a = string.format("%s f34 a=%+.2f n=%d", boss.actionState, boss.angle or 0, boss.crestTrailCount or 0)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, boss.x + 76, boss.y + 4, 0.62, 316, 153,
            { subTag = string.format("f34 a=%+.2f", boss.angle or 0), showHero = false })
          p.x, p.y = -240, -36
          stepSim(simW, p, boss, simCam, 4)
          local _, l2b = formatTelemetry(boss, "f38", nil)
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, boss.x + 76, boss.y + 4, 0.62, 316, 153,
            { subTag = string.format("f38 a=%+.2f", boss.angle or 0), showHero = false })
          drawCellChrome(3, isPortrait and "3. BURROW ±π" or "3. BURROW_CHASE (±π CRISTA)", l1a, l2b, "tb")
        end

        -- Panel 4: AMBUSH_BREACH -> RECOVERY f+2 (stencil + blend)
        do
          local ix, iy = cellOrigin(4)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 0, 10, 1, 1)
          boss.actionState = "BREACH_WINDUP"
          boss.actionTimer = 1
          boss.maxActionTimer = 46
          boss.breachX, boss.breachY = 0, 10
          boss.breachRadius = 86
          boss.breachChainsLeft = 1
          boss.breachLocked = true
          boss.isSubmerged = true
          boss.isTargetable = false
          p.x, p.y = 185, 25
          stepSim(simW, p, boss, simCam, 47)
          local l1a = string.format("BREACH f46 cA=%.2f", (boss.craterA and boss.craterA.open) or 0)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, -25, -25, 0.48, 316, 153,
            { subTag = "BREACH f46", showHero = true })
          stepSim(simW, p, boss, simCam, 6)
          local l1b, l2b = formatTelemetry(boss, "f+2", nil)
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, -25, -25, 0.48, 316, 153,
            { subTag = "REC f+2", showHero = true })
          drawCellChrome(4, isPortrait and "4. BREACH->REC" or "4. AMBUSH_BREACH -> RECOVERY", l1b, l2b, "tb")
        end

        -- Panel 5: Vertical DUNE_LEAP (+Y down | -Y up) Left/Right
        do
          local ix, iy = cellOrigin(5)
          -- Left: +Y downward leap
          local simW1, p1, boss1, simCam1 = createSimContext("KNIGHT")
          forceReadyCombatState(boss1, 0, -115, 1, 1)
          boss1.actionState = "LEAP_WINDUP"
          boss1.actionTimer = 1
          boss1.maxActionTimer = 28
          boss1.leapStartX, boss1.leapStartY = 0, -115
          boss1.leapLandX, boss1.leapLandY = 8, 145
          boss1.leapCurveSide = 1
          boss1.leapLanded = false
          boss1.leapPuddleIdx = 0
          boss1.craterA = { x = 0, y = -97, rx = 68, ry = 28, open = 1.0, targetOpen = 1.0 }
          boss1.craterB = { x = 8, y = 163, rx = 70, ry = 29, open = 0.0, targetOpen = 0.0 }
          boss1.activeLeapTel = bossHazards.addTelegraph(simW1, {
            type = "SAND_LEAP_LAND", startX = 0, startY = -105, x = 8, y = 155,
            radius = 104, timer = 53, maxTimer = 80, damage = 0, boss = boss1, followBoss = false, isPhase2 = false, morph = 0,
          })
          p1.x, p1.y = 140, 120
          stepSim(simW1, p1, boss1, simCam1, 41)
          renderSimIntoCanvas(simW1, p1, boss1, ix, iy, leftW, innerH, 28, 12, 0.46, 157, 308,
            { subTag = "+Y p=0.77", showHero = false })

          -- Right: -Y upward leap
          local simW2, p2, boss2, simCam2 = createSimContext("KNIGHT")
          forceReadyCombatState(boss2, 0, 145, -1, 1)
          boss2.actionState = "LEAP_WINDUP"
          boss2.actionTimer = 1
          boss2.maxActionTimer = 28
          boss2.leapStartX, boss2.leapStartY = 0, 145
          boss2.leapLandX, boss2.leapLandY = 8, -115
          boss2.leapCurveSide = -1
          boss2.leapLanded = false
          boss2.leapPuddleIdx = 0
          boss2.craterA = { x = 0, y = 163, rx = 68, ry = 28, open = 1.0, targetOpen = 1.0 }
          boss2.craterB = { x = 8, y = -97, rx = 70, ry = 29, open = 0.0, targetOpen = 0.0 }
          boss2.activeLeapTel = bossHazards.addTelegraph(simW2, {
            type = "SAND_LEAP_LAND", startX = 0, startY = 155, x = 8, y = -105,
            radius = 104, timer = 53, maxTimer = 80, damage = 0, boss = boss2, followBoss = false, isPhase2 = false, morph = 0,
          })
          p2.x, p2.y = 140, -100
          stepSim(simW2, p2, boss2, simCam2, 38)
          local l1b, l2b = formatTelemetry(boss2, "-Y", nil)
          renderSimIntoCanvas(simW2, p2, boss2, ix + leftW + 2, iy, rightW, innerH, 28, -10, 0.46, 157, 308,
            { subTag = "-Y p=0.71", showHero = false })
          drawCellChrome(5, isPortrait and "5. LEAP +Y|-Y" or "5. DUNE_LEAP VERT (+Y | -Y)", l1b, l2b, "lr")
        end

        -- Panel 6: Diagonal P2 DUNE_LEAP + Hero Z-Order
        do
          local ix, iy = cellOrigin(6)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -145, -55, 1, 2)
          boss.actionState = "LEAP_WINDUP"
          boss.actionTimer = 1
          boss.maxActionTimer = 28
          boss.leapStartX, boss.leapStartY = -145, -55
          boss.leapLandX, boss.leapLandY = 145, 95
          boss.leapLanded = false
          boss.leapPuddleIdx = 0
          boss.craterA = { x = -145, y = -37, rx = 68, ry = 28, open = 1.0, targetOpen = 1.0 }
          boss.craterB = { x = 145, y = 113, rx = 70, ry = 29, open = 0.0, targetOpen = 0.0 }
          boss.activeLeapTel = bossHazards.addTelegraph(simW, {
            type = "SAND_LEAP_LAND", startX = -145, startY = -45, x = 145, y = 105,
            radius = 104, timer = 47, maxTimer = 74, damage = 0, boss = boss, followBoss = false, isPhase2 = true, morph = 1.0,
          })
          p.x, p.y = -6, -130
          stepSim(simW, p, boss, simCam, 26)
          local l1, l2 = formatTelemetry(boss, "p=0.54", "Z")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, 0, -22, 0.58, 316, 308,
            { subTag = "P2 LEAP + HERO", showHero = true })
          drawCellChrome(6, isPortrait and "6. DIAG P2 Z" or "6. DIAG P2 + HERO Z-ORDER", l1, l2, nil)
        end

        -- Panel 7: COIL_DASH_PIVOT -> Pass 2 reversal
        do
          local ix, iy = cellOrigin(7)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -120, 0, 1, 1)
          boss.actionState = "COIL_DASH_WINDUP"
          boss.actionTimer = 1
          boss.maxActionTimer = 28
          boss.coilAnchorX, boss.coilAnchorY = boss.x, boss.y
          boss.coilTension = 0
          boss.coilPassesLeft = 2
          boss.coilDashAngle = 0
          boss.coilDashHit = false
          boss.damageMitigation = 0.45
          p.x, p.y = -65, 22
          stepSim(simW, p, boss, simCam, 45)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, boss.x, boss.y + 8, 0.52, 316, 153,
            { subTag = "PIVOT f6", showHero = true })
          stepSim(simW, p, boss, simCam, 22)
          local l1b, l2b = formatTelemetry(boss, "p2+8", nil)
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, boss.x, boss.y + 8, 0.52, 316, 153,
            { subTag = "PASS2 f+8", showHero = true })
          drawCellChrome(7, isPortrait and "7. COIL PIVOT" or "7. COIL_DASH_PIVOT -> PASS 2", l1b, l2b, "tb")
        end

        -- Panel 8: DUNE_LEAP -> LEAP_EXIT f+6 (continuous uncoil + stencil)
        do
          local ix, iy = cellOrigin(8)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -145, -20, 1, 1)
          boss.actionState = "LEAP_WINDUP"
          boss.actionTimer = 1
          boss.maxActionTimer = 28
          boss.leapStartX, boss.leapStartY = -145, -20
          boss.leapLandX, boss.leapLandY = 135, 30
          boss.leapLanded = false
          boss.leapPuddleIdx = 0
          boss.craterA = { x = -145, y = -2, rx = 68, ry = 28, open = 1.0, targetOpen = 1.0 }
          boss.craterB = { x = 135, y = 48, rx = 70, ry = 29, open = 0.0, targetOpen = 0.0 }
          boss.activeLeapTel = bossHazards.addTelegraph(simW, {
            type = "SAND_LEAP_LAND", startX = -145, startY = -10, x = 135, y = 40,
            radius = 104, timer = 53, maxTimer = 80, damage = 0, boss = boss, followBoss = false, isPhase2 = false, morph = 0,
          })
          p.x, p.y = -20, 110
          stepSim(simW, p, boss, simCam, 52)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, 55, 0, 0.50, 316, 153,
            { subTag = "LEAP p=0.98", showHero = false, drawCrosshairAt = { 135, 30 } })
          stepSim(simW, p, boss, simCam, 7)
          local l1b, l2b = formatTelemetry(boss, "f+6", nil)
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, 55, 0, 0.50, 316, 153,
            { subTag = "EXIT f+6", showHero = false, drawCrosshairAt = { 135, 30 } })
          drawCellChrome(8, isPortrait and "8. LEAP->EXIT" or "8. DUNE_LEAP -> LEAP_EXIT f+6", l1b, l2b, "tb")
        end

      elseif scene == "boss5_tail_whip_qa" then
        -- 4 large panels (2x2 Desktop & Mobile): real startAttack turn-around TAIL_WHIP (F1 & F2 windup + apex crescent slash)

        -- Panel 1: F1 TAIL_WHIP_WINDUP (hero starts in front of head -> Apophis turns back & lifts tail, 144 deg ochre arc)
        do
          local ix, iy = cellOrigin(1)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 70, 0, 1, 1)
          p.x, p.y = boss.segments[1].x + 115, boss.segments[1].y + 22
          apophis.startAttack(simW, p, boss, "TAIL_WHIP", bossHazards, nil)
          boss.comboChainCount = 1
          stepSim(simW, p, boss, simCam, 24)
          local cx = (boss.tailWhipPivotX or boss.segments[10].x) * 0.55 + (boss.segments[5].x or 0) * 0.45
          local cy = (boss.tailWhipPivotY or boss.segments[10].y) * 0.55 + (boss.segments[5].y or 0) * 0.45
          local l1, l2 = formatTelemetry(boss, "f24", "F1")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, cx + 10, cy + 4, isPortrait and 0.44 or 0.68, innerW, innerH,
            { subTag = "F1 TURN WINDUP f24", showHero = true })
          drawCellChrome(1, isPortrait and "1. F1 VIRA+WINDUP" or "1. F1 TAIL_WHIP_WINDUP (VIRA DE COSTAS)", l1, l2, nil)
        end

        -- Panel 2: F1 TAIL_WHIP APEX (tail crosses center + golden crescent slash arc reaching exact hitbox radius)
        do
          local ix, iy = cellOrigin(2)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 70, 0, 1, 1)
          p.x, p.y = boss.segments[1].x + 115, boss.segments[1].y + 22
          apophis.startAttack(simW, p, boss, "TAIL_WHIP", bossHazards, nil)
          boss.comboChainCount = 1
          stepSim(simW, p, boss, simCam, 41)
          local cx = (boss.tailWhipPivotX or boss.segments[10].x) * 0.55 + (boss.segments[5].x or 0) * 0.45
          local cy = (boss.tailWhipPivotY or boss.segments[10].y) * 0.55 + (boss.segments[5].y or 0) * 0.45
          local l1, l2 = formatTelemetry(boss, "f09", "F1")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, cx + 10, cy + 4, isPortrait and 0.44 or 0.68, innerW, innerH,
            { subTag = "F1 APEX + SLASH", showHero = true })
          drawCellChrome(2, isPortrait and "2. F1 CHICOTE" or "2. F1 TAIL_WHIP APEX (CRESCENTE)", l1, l2, nil)
        end

        -- Panel 3: F2 TAIL_WHIP_WINDUP (emerald pincer glow + synced emerald 144 deg sweep arc)
        do
          local ix, iy = cellOrigin(3)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, 70, 0, 1, 2)
          p.x, p.y = boss.segments[10].x - 125, boss.segments[10].y + 42
          apophis.startAttack(simW, p, boss, "TAIL_WHIP", bossHazards, nil)
          boss.comboChainCount = 1
          stepSim(simW, p, boss, simCam, 21)
          local pv = boss.segments[10]
          local l1, l2 = formatTelemetry(boss, "f21", "F2")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, pv.x - 40, pv.y + 8, isPortrait and 0.44 or 0.68, innerW, innerH,
            { subTag = "F2 WINDUP f21", showHero = true })
          drawCellChrome(3, isPortrait and "3. F2 WINDUP" or "3. F2 TAIL_WHIP_WINDUP (PINCA)", l1, l2, nil)
        end

        -- Panel 4: F2 TAIL_WHIP APEX (emerald crescent + fanned 3 SANDSTONE_SHARD + 2 BILE_SHARD from pincer tip)
        do
          local ix, iy = cellOrigin(4)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, 70, 0, 1, 2)
          p.x, p.y = boss.segments[10].x - 125, boss.segments[10].y + 42
          apophis.startAttack(simW, p, boss, "TAIL_WHIP", bossHazards, nil)
          boss.comboChainCount = 1
          stepSim(simW, p, boss, simCam, 37)
          local pv = boss.segments[10]
          local l1, l2 = formatTelemetry(boss, "f09", "F2")
          l1 = string.format("PROJS=%d %s", #(simW.bossProjectiles or {}), l1)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, pv.x - 40, pv.y + 8, isPortrait and 0.44 or 0.68, innerW, innerH,
            { subTag = "F2 APEX + 5 SHARDS", showHero = true })
          drawCellChrome(4, isPortrait and "4. F2 PINCA" or "4. F2 TAIL_WHIP APEX (3S+2B)", l1, l2, nil)
        end

      elseif scene == "boss5_eggs_qa" then
        -- 4 large panels (2x2 Desktop & Mobile): interactive destructible chitinous eggs
        local function makeQaEgg(boss, idNum, x, y, z, isP2, state, flightT, hatchT, hpFrac, startX, startY, startZ, targetX, targetY)
          local mhp = max(1, floor((boss.maxHp or 46500) * 0.018 + 0.5))
          return {
            id = 920000 + idNum, baseType = "APOPHIS_EGG", type = "APOPHIS_EGG", name = "APOPHIS_EGG",
            isBoss = false, isBossSubTarget = true, isApophisEgg = true, ownerBoss = boss,
            active = true, isTargetable = (state == "LANDED"), eggState = state, eggResolved = false,
            isPhase2 = isP2, x = x, y = y, z = z, radius = 18,
            startX = startX, startY = startY, startZ = startZ,
            targetX = targetX, targetY = targetY, arcHeight = 96,
            flightTimer = flightT, flightMaxTimer = 28,
            hatchTimer = hatchT, hatchMaxTimer = 108,
            hp = max(1, floor(mhp * (hpFrac or 1.0) + 0.5)), maxHp = mhp,
            color = isP2 and "#44f05c" or "#e8c588",
            hitFlash = 0, dead = false, xp = 0, seed = idNum * 1.9,
          }
        end

        -- Panel 1: F1 EGGS FLYING (2 ovoid eggs arcing mid-air with landing targets & parabolic trail)
        do
          local ix, iy = cellOrigin(1)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 55, 10, -1, 1)
          boss.actionState = "BROOD_SPAWN"; boss.actionTimer = 18; boss.maxActionTimer = 44; boss.jawOpen = 0.85
          p.x, p.y = -140, 45
          boss.activeEggs = {
            makeQaEgg(boss, 1, -28, -16, 86, false, "FLYING", 16, 108, 1.0, 26, -6, 36, -68, -24),
            makeQaEgg(boss, 2, -62, 58, 68, false, "FLYING", 12, 108, 1.0, 24, 18, 36, -98, 76),
          }
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, -10, 12, isPortrait and 0.48 or 0.72, innerW, innerH,
            { subTag = "F1 ARREMESSO", showHero = true })
          drawCellChrome(1, isPortrait and "1. F1 VOO" or "1. F1 OVOS OVAIS EM ARCO PARABOLICO", "EGGS=2 flight=28f", "alvo pouso + rastro", nil)
        end

        -- Panel 2: F1 EGGS LANDED (ovoid ochre cocoons w/ sand nest, countdown ring & clear HP bar)
        do
          local ix, iy = cellOrigin(2)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 75, 10, -1, 1)
          p.x, p.y = -140, 45
          boss.activeEggs = {
            makeQaEgg(boss, 3, -55, -24, 0, false, "LANDED", 0, 74, 1.0),
            makeQaEgg(boss, 4, -80, 62, 0, false, "LANDED", 0, 52, 0.56),
          }
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, -10, 16, isPortrait and 0.48 or 0.72, innerW, innerH,
            { subTag = "F1 POUSADOS", showHero = true })
          drawCellChrome(2, isPortrait and "2. F1 POUSO" or "2. F1 OVOS OVAIS + NINHO / ANEL / HP", "EGGS=2 hatch=108f", "fissuras + barra livre", nil)
        end

        -- Panel 3: F2 EGGS URGENT (3 obsidian-emerald ovoid cocoons pulsing/cracking <35%)
        do
          local ix, iy = cellOrigin(3)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, 78, 12, -1, 2)
          p.x, p.y = -150, 48
          boss.activeEggs = {
            makeQaEgg(boss, 5, -45, -48, 0, true, "LANDED", 0, 26, 1.0),
            makeQaEgg(boss, 6, -98, 18, 0, true, "LANDED", 0, 18, 0.42),
            makeQaEgg(boss, 7, -42, 78, 0, true, "LANDED", 0, 32, 1.0),
          }
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, -10, 14, isPortrait and 0.48 or 0.72, innerW, innerH,
            { subTag = "F2 URGENTE <35%", showHero = true })
          drawCellChrome(3, isPortrait and "3. F2 URGENTE" or "3. F2 OVOS OVAIS QUITINOSOS (<35%)", "EGGS=3 nucleo+tremor", "esmeralda pulsante", nil)
        end

        -- Panel 4: F2 HATCH + BROOD + RESIDUAL EGG SHELL
        do
          local ix, iy = cellOrigin(4)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, 80, 12, -1, 2)
          p.x, p.y = -150, 48
          boss.activeEggs = {
            makeQaEgg(boss, 8, -42, 72, 0, true, "LANDED", 0, 20, 0.34),
          }
          boss.eggShells[1] = {
            active = true, x = -78, y = -20, isPhase2 = true, hatched = true,
            life = 160, maxLife = 180, seed = 2.4, stamp = 1,
          }
          local br = spawner.spawnEnemy(simW, worldMod, "STALKER", -78, -20, { hpMult = 0.45 })
          if br then
            br.isApophisBrood = true; br.scale = 0.85; br.xp = 0; br.ownerBoss = boss
            br.stalkerState = "EXPOSED"; br.stalkerTimer = 120; br.isTargetable = true
          end
          simW.grid:rebuild(simW.enemies)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, -10, 14, isPortrait and 0.48 or 0.72, innerW, innerH,
            { subTag = "ECLOSAO + CASCA", showHero = true })
          drawCellChrome(4, isPortrait and "4. ECLOSAO" or "4. F2 ECLOSAO -> STALKER + CASCA", "BROOD=1 SHELL=1", "zero XP / zero drops", nil)
        end

      elseif scene == "boss5_outcrops_qa" then
        local function makeQaOutcrop(idNum, x, y, isP2, eruptT, hits)
          return {
            id = 935000 + idNum, x = x, y = y, radius = 28,
            life = 900, maxLife = 900, eruptTimer = eruptT or 0, eruptMaxTimer = 14,
            hitsTaken = hits or 0, maxHits = 2, isPhase2 = isP2, seed = idNum * 1.4, dead = false,
          }
        end
        -- Panel 1: F1 outcrops erected (1 full, 1 erupting mid-rise)
        do
          local ix, iy = cellOrigin(1)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 15, 25, -1, 1)
          p.x, p.y = -175, 48
          boss.outcrops = {
            makeQaOutcrop(1, -110, -35, false, 0, 0),
            makeQaOutcrop(2, -135, 92, false, 7, 0),
          }
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, -25, 22, isPortrait and 0.46 or 0.68, innerW, innerH,
            { subTag = "F1 OUTCROPS (CAP 2)", showHero = true })
          drawCellChrome(1, isPortrait and "1. F1 PILARES" or "1. F1 AFLORAMENTOS DE ARENITO", "OUTCROPS=2 r=28 life=900f", "erupcao 14f + colisao suave", nil)
        end
        -- Panel 2: F2 outcrops w/ emerald veins + 1 cracked from shard absorption
        do
          local ix, iy = cellOrigin(2)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, 45, 20, -1, 2)
          p.x, p.y = -180, 42
          boss.outcrops = {
            makeQaOutcrop(3, -115, -45, true, 0, 1),
            makeQaOutcrop(4, -148, 86, true, 0, 0),
            makeQaOutcrop(5, 165, -42, true, 0, 0),
          }
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, 0, 18, isPortrait and 0.44 or 0.64, innerW, innerH,
            { subTag = "F2 CAP 3 + RACHADURA", showHero = true })
          drawCellChrome(2, isPortrait and "2. F2 + VEIOS" or "2. F2 VEIOS ESMERALDA + RACHADURA", "OUTCROPS=3 hits=1/2", "bloqueia shards", nil)
        end
        -- Panel 3: SERPENT_COIL_DASH charging toward outcrop with hero baiting behind it
        do
          local ix, iy = cellOrigin(3)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -135, 15, 1, 1)
          p.x, p.y = 148, 20
          boss.outcrops = { makeQaOutcrop(6, 56, 15, false, 0, 0) }
          boss.actionState = "SERPENT_COIL_DASH"; boss.actionTimer = 28; boss.maxActionTimer = 38
          boss.coilDashAngle = 0; boss.coilPassesLeft = 2; boss.damageMitigation = 0.45
          stepSim(simW, p, boss, simCam, 8)
          local l1, l2 = formatTelemetry(boss, "f8", "F1")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, -10, 15, isPortrait and 0.44 or 0.66, innerW, innerH,
            { subTag = "COIL DASH -> PILAR", showHero = true })
          drawCellChrome(3, isPortrait and "3. INVESTIDA" or "3. COIL_DASH RUMANDO AO PILAR", l1, l2, nil)
        end
        -- Panel 4: Live FSM impact shattering outcrop -> STAGGERED_EXPOSED 135f (+35%)
        do
          local ix, iy = cellOrigin(4)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -10, 15, 1, 1)
          p.x, p.y = 155, 20
          boss.outcrops = { makeQaOutcrop(7, 52, 15, false, 0, 0) }
          boss.actionState = "SERPENT_COIL_DASH"; boss.actionTimer = 26; boss.maxActionTimer = 38
          boss.coilDashAngle = 0; boss.coilPassesLeft = 2; boss.damageMitigation = 0.45
          stepSim(simW, p, boss, simCam, 4)
          local l1, l2 = formatTelemetry(boss, "HIT!", "F1")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, 10, 15, isPortrait and 0.44 or 0.66, innerW, innerH,
            { subTag = "IMPACTO -> STAGGERED", showHero = true })
          drawCellChrome(4, isPortrait and "4. ATORDOADO!" or "4. IMPACTO -> STAGGERED 135F (+35%)", l1, l2, nil)
        end

      elseif scene == "boss5_ring_qa" then
        -- Panel 1: RING_WINDUP showing ~295° obsidian-emerald wall telegraph + glowing ~65° mint/gold escape gap
        do
          local ix, iy = cellOrigin(1)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -185, 0, 1, 2)
          boss.hp = floor(boss.maxHp * 0.42); boss.ringCooldown = 0
          p.x, p.y = 0, 0
          apophis.startAttack(simW, p, boss, "SERPENT_RING", bossHazards, nil)
          stepSim(simW, p, boss, simCam, 14)
          local l1, l2 = formatTelemetry(boss, "f14", "F2")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, 0, 0, isPortrait and 0.34 or 0.56, innerW, innerH,
            { subTag = "BRECHA ~65° MENTA/OURO", showHero = true })
          drawCellChrome(1, isPortrait and "1. RING WINDUP" or "1. F2 RING_WINDUP (28F + BRECHA 65°)", l1, l2, nil)
        end
        -- Panel 2: SERPENT_RING mid-coil (~295°) with converging dorsal BILE_SHARDs toward center
        do
          local ix, iy = cellOrigin(2)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, -185, 0, 1, 2)
          boss.hp = floor(boss.maxHp * 0.42); boss.ringCooldown = 0
          p.x, p.y = 18, -12
          apophis.startAttack(simW, p, boss, "SERPENT_RING", bossHazards, nil)
          stepSim(simW, p, boss, simCam, 68)
          local l1, l2 = formatTelemetry(boss, "f68", "F2")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, 0, 0, isPortrait and 0.34 or 0.56, innerW, innerH,
            { subTag = "BILE SHARDS CONVERG.", showHero = true })
          drawCellChrome(2, isPortrait and "2. SERPENT RING" or "2. F2 SERPENT_RING (72F, MIT=35%)", l1, l2, nil)
        end
        -- Panel 3: RING_LUNGE snapping straight through center
        do
          local ix, iy = cellOrigin(3)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -185, 0, 1, 2)
          boss.hp = floor(boss.maxHp * 0.42); boss.ringCooldown = 0
          p.x, p.y = 0, 0
          apophis.startAttack(simW, p, boss, "SERPENT_RING", bossHazards, nil)
          stepSim(simW, p, boss, simCam, 100)
          p.x, p.y = -72, 18
          stepSim(simW, p, boss, simCam, 6)
          local l1, l2 = formatTelemetry(boss, "f106", "F2")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, 0, 0, isPortrait and 0.34 or 0.56, innerW, innerH,
            { subTag = "BOTE PELO CENTRO", showHero = true })
          drawCellChrome(3, isPortrait and "3. RING LUNGE" or "3. F2 RING_LUNGE (26F, 0.72x DMG)", l1, l2, nil)
        end
        -- Panel 4: Hero escaped through gap -> whiffed lunge -> STAGGERED_EXPOSED(75f)
        do
          local ix, iy = cellOrigin(4)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -185, 0, 1, 2)
          boss.hp = floor(boss.maxHp * 0.42); boss.ringCooldown = 0
          p.x, p.y = 0, 0
          apophis.startAttack(simW, p, boss, "SERPENT_RING", bossHazards, nil)
          stepSim(simW, p, boss, simCam, 30)
          p.x, p.y = -225, -135
          stepSim(simW, p, boss, simCam, 100)
          local l1, l2 = formatTelemetry(boss, "f130", "F2")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, -30, -10, isPortrait and 0.33 or 0.54, innerW, innerH,
            { subTag = "ESCAPOU -> STAGGER 75F", showHero = true })
          drawCellChrome(4, isPortrait and "4. STAGGER 75F" or "4. ESCAPE PELA BRECHA -> STAGGERED 75F", l1, l2, nil)
        end

      elseif scene == "boss5_coil_dash_qa" then
        -- 4 panels: Phase 04 coiled-spring windup, borderless wind-wash/fissure cue, elastic dash & pivot
        local function makeCoilOutcrop(idNum, x, y, isP2)
          return {
            id = 945000 + idNum, x = x, y = y, radius = 28,
            life = 900, maxLife = 900, eruptTimer = 0, eruptMaxTimer = 14,
            hitsTaken = 0, maxHits = 2, isPhase2 = isP2, seed = idNum * 1.6, dead = false,
          }
        end

        -- Panel 1: F1 WINDUP (p=0.22 | p=0.88 + OUTCROP)
        do
          local ix, iy = cellOrigin(1)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -125, 10, 1, 1)
          p.x, p.y = 215, 10
          boss.outcrops = { makeCoilOutcrop(1, 88, 10, false) }
          apophis.startAttack(simW, p, boss, "SERPENT_COIL_DASH", bossHazards, nil)
          stepSim(simW, p, boss, simCam, 6) -- p ~ 0.22
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, isPortrait and -60 or -35, 10, isPortrait and 0.28 or 0.56, innerW, topH,
            { subTag = "F1 WINDUP p=0.22", showHero = true })
          stepSim(simW, p, boss, simCam, 19) -- p ~ 0.89 (locked, coiled S + dust jets)
          local l1b, l2b = formatTelemetry(boss, string.format("t=%.2f", boss.coilTension or 0), "F1")
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, isPortrait and -60 or -35, 10, isPortrait and 0.28 or 0.56, innerW, botH,
            { subTag = "LOCKED p=0.89 + PILAR", showHero = true })
          drawCellChrome(1, isPortrait and "1. F1 MOLA S" or "1. F1 WINDUP (p=0.22 | p=0.89 + PILAR)", l1b, l2b, "tb")
        end

        -- Panel 2: F1 COIL_DASH elastic burst f+5 toward outcrop
        do
          local ix, iy = cellOrigin(2)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -140, 10, 1, 1)
          p.x, p.y = 225, 10
          boss.outcrops = { makeCoilOutcrop(2, 132, 10, false) }
          apophis.startAttack(simW, p, boss, "SERPENT_COIL_DASH", bossHazards, nil)
          stepSim(simW, p, boss, simCam, 33) -- 28 windup + 5 dash
          local l1, l2 = formatTelemetry(boss, "f+5", "F1")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, isPortrait and -45 or -15, 10, isPortrait and 0.28 or 0.58, innerW, innerH,
            { subTag = "ARRANCADA f+5 -> PILAR", showHero = true })
          drawCellChrome(2, isPortrait and "2. F1 ARRANCADA" or "2. F1 COIL_DASH (ARRANCADA f+5 -> PILAR)", l1, l2, nil)
        end

        -- Panel 3: F2 WINDUP (p=0.88 locked, obsidian S-coil + collar slits + subtle emerald sparks)
        do
          local ix, iy = cellOrigin(3)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, -130, 8, 1, 2)
          p.x, p.y = 205, 8
          boss.outcrops = { makeCoilOutcrop(3, 98, 8, true) }
          apophis.startAttack(simW, p, boss, "SERPENT_COIL_DASH", bossHazards, nil)
          stepSim(simW, p, boss, simCam, 19) -- 19/22 ~ 0.86
          local l1, l2 = formatTelemetry(boss, string.format("t=%.2f", boss.coilTension or 0), "F2")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, isPortrait and -60 or -35, 8, isPortrait and 0.28 or 0.58, innerW, innerH,
            { subTag = "F2 LOCKED p=0.86", showHero = true })
          drawCellChrome(3, isPortrait and "3. F2 MOLA S" or "3. F2 WINDUP TRAVADO (ZERO PISTA NEON)", l1, l2, nil)
        end

        -- Panel 4: F2 COIL_DASH_PIVOT -> PASS 2 reversal
        do
          local ix, iy = cellOrigin(4)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, -140, -10, 1, 2)
          p.x, p.y = -45, 78
          apophis.startAttack(simW, p, boss, "SERPENT_COIL_DASH", bossHazards, nil)
          stepSim(simW, p, boss, simCam, 22 + 34 + 10) -- mid-pivot
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, boss.x - 10, boss.y + 12, isPortrait and 0.28 or 0.50, innerW, topH,
            { subTag = "F2 PIVOT f10", showHero = true })
          stepSim(simW, p, boss, simCam, 14) -- pass 2 launch
          local l1b, l2b = formatTelemetry(boss, "p2+8", "F2")
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, boss.x - 10, boss.y + 12, isPortrait and 0.28 or 0.50, innerW, botH,
            { subTag = "F2 PASS 2 f+8", showHero = true })
          drawCellChrome(4, isPortrait and "4. F2 PIVOT" or "4. F2 COIL_DASH_PIVOT -> PASS 2", l1b, l2b, "tb")
        end

      elseif scene == "boss5_leap_f1_qa" then
        -- 4 panels: Phase 06 F1 DUNE_LEAP (snout-dip windup, closed craterB mid-air + sand cascade, piercing burst, impact -> LEAP_EXIT)
        local function setupF1Leap()
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, -150, 8, 1, 1)
          p.x, p.y = 148, 8
          apophis.startAttack(simW, p, boss, "DUNE_LEAP", bossHazards, nil)
          return simW, p, boss, simCam
        end

        -- Panel 1: F1 LEAP_WINDUP f=24 (gather + snout dip + trembling takeoff sand, closed craterA)
        do
          local ix, iy = cellOrigin(1)
          local simW, p, boss, simCam = setupF1Leap()
          stepSim(simW, p, boss, simCam, 24)
          local l1, l2 = formatTelemetry(boss, string.format("z=%.0f sA=%.0f", boss.segments[1].z or 0, (boss.craterA and boss.craterA.slumpRx) or 0), "F1")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, isPortrait and -48 or 0, 8, isPortrait and 0.27 or 0.62, innerW, innerH,
            { subTag = "WINDUP f=24 (BICO+TREMOR)", showHero = true })
          drawCellChrome(1, isPortrait and "1. F1 WINDUP" or "1. F1 LEAP_WINDUP f=24 (MERGULHO + AREIA TREMULA)", l1, l2, nil)
        end

        -- Panel 2: F1 DUNE_LEAP p=0.45 (mid-air: craterB 100% closed, organic ripple target, sand cascade, lance tuck, drill snout)
        do
          local ix, iy = cellOrigin(2)
          local simW, p, boss, simCam = setupF1Leap()
          stepSim(simW, p, boss, simCam, 28 + 23)
          local l1, l2 = formatTelemetry(boss, string.format("p=0.45 pB=%.0f", (boss.craterB and boss.craterB.pitRx) or 0), "F1")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, isPortrait and -10 or 0, -28, isPortrait and 0.34 or 0.62, innerW, innerH,
            { subTag = "MEIO DO VOO (craterB=0)", showHero = true })
          drawCellChrome(2, isPortrait and "2. VOO p=0.45" or "2. F1 DUNE_LEAP p=0.45 (craterB FECHADO + CASCATA)", l1, l2, nil)
        end

        -- Panel 3: F1 DUNE_LEAP p=0.86 (head piercing craterB explosively)
        do
          local ix, iy = cellOrigin(3)
          local simW, p, boss, simCam = setupF1Leap()
          stepSim(simW, p, boss, simCam, 28 + 45)
          local l1, l2 = formatTelemetry(boss, string.format("p=0.86 pB=%.0f", (boss.craterB and boss.craterB.pitRx) or 0), "F1")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, isPortrait and 20 or 12, -24, isPortrait and 0.34 or 0.62, innerW, innerH,
            { subTag = "PERFURACAO p=0.86", showHero = true })
          drawCellChrome(3, isPortrait and "3. RUPTURA p=0.86" or "3. F1 DUNE_LEAP p=0.86 (PERFURACAO + EXPLOSAO)", l1, l2, nil)
        end

        -- Panel 4: F1 IMPACTO p=0.96 | LEAP_EXIT f+6 (top/bottom split)
        do
          local ix, iy = cellOrigin(4)
          local simW, p, boss, simCam = setupF1Leap()
          stepSim(simW, p, boss, simCam, 28 + 50)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, isPortrait and 35 or 25, -8, isPortrait and 0.32 or 0.52, innerW, topH,
            { subTag = "IMPACTO p=0.96", showHero = true })
          stepSim(simW, p, boss, simCam, 8)
          local l1b, l2b = formatTelemetry(boss, "EXIT f+6", "F1")
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, isPortrait and 35 or 45, -2, isPortrait and 0.32 or 0.52, innerW, botH,
            { subTag = "LEAP_EXIT f+6", showHero = true })
          drawCellChrome(4, isPortrait and "4. IMPACTO|EXIT" or "4. F1 IMPACTO p=0.96 | LEAP_EXIT f+6", l1b, l2b, "tb")
        end

      elseif scene == "boss5_flip_fade_qa" then
        -- 4 close-up panels validating single-pass cylindrical roll on Phase 1 & Phase 2 side flips
        local function countFadingSegs(boss)
          local n = 0
          for i = 1, 16 do
            if boss.segFlipFrom[i] ~= boss.segFlip[i] and (boss.segFlipProg[i] or 1) < 0.999 then
              n = n + 1
            end
          end
          return n
        end

        local function applyUniformFadeSample(simW, boss, progVal)
          for i = 1, 16 do
            boss.segFlipFrom[i] = -1
            boss.segFlip[i] = 1
            boss.segFlipProg[i] = progVal
          end
          boss._segFlipLastFc = simW.frameCount
        end

        local function drawQuadDividers(ix, iy)
          lg.setScissor()
          lg.setCanvas({ sheetCanvas, stencil = true })
          lg.origin()
          lg.setShader()
          lg.setBlendMode("alpha", "alphamultiply")
          lg.setColor(0.86, 0.68, 0.30, 0.72)
          lg.rectangle("fill", ix, iy + topH, innerW, 2)
          lg.rectangle("fill", ix + leftW, iy, 2, innerH)
        end

        local function renderStripPanel(cellIdx, phaseNum, titleText, footL1, footL2)
          local ix, iy = cellOrigin(cellIdx)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 55, 8, 1, phaseNum)
          boss.actionState = "CHASE"
          boss.jawOpen = (phaseNum == 2) and 0.56 or 0.34
          p.x, p.y = 400, 8
          local segs = boss.segments
          local cx = (segs[1].x + segs[10].x) * 0.5
          local cy = (segs[1].y + segs[10].y) * 0.5 - 6
          local zSub = isPortrait and 0.78 or 0.94
          local vals = { 0.0, 0.30, 0.50, 0.75 }
          local tags = { "t=0.00 s=-1.00", "t=0.30 s=-0.57", "t=0.50 s=0.00", "t=0.75 s=+0.69" }
          local xs = { ix, ix + leftW + 2, ix, ix + leftW + 2 }
          local ys = { iy, iy, iy + topH + 2, iy + topH + 2 }
          local ws = { leftW, rightW, leftW, rightW }
          local hs = { topH, topH, botH, botH }
          for k = 1, 4 do
            applyUniformFadeSample(simW, boss, vals[k])
            renderSimIntoCanvas(simW, p, boss, xs[k], ys[k], ws[k], hs[k], cx, cy, zSub, ws[k], hs[k],
              { subTag = tags[k], showHero = false })
          end
          drawQuadDividers(ix, iy)
          drawCellChrome(cellIdx, titleText, footL1, footL2, nil)
        end

        -- Panel 1: Phase 1 live U-turn cascade (capture first tick with >= 4 rolling scales, up to 75f)
        do
          local ix, iy = cellOrigin(1)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 35, -30, 1, 1)
          p.x, p.y = -210, 120
          local fadingCnt = 0
          local hitStep = 0
          local bestCnt = -1
          local bestStep = 1
          for step = 1, 75 do
            stepSim(simW, p, boss, simCam, 1)
            local c = countFadingSegs(boss)
            if c > bestCnt then
              bestCnt = c
              bestStep = step
            end
            if c >= 4 then
              fadingCnt = c
              hitStep = step
              break
            end
          end
          if hitStep == 0 then
            simW, p, boss, simCam = createSimContext("KNIGHT")
            forceReadyCombatState(boss, 35, -30, 1, 1)
            p.x, p.y = -210, 120
            stepSim(simW, p, boss, simCam, bestStep)
            fadingCnt = countFadingSegs(boss)
            hitStep = bestStep
          end
          local segs = boss.segments
          local cx = (segs[1].x + segs[11].x) * 0.5
          local cy = (segs[1].y + segs[11].y) * 0.5 - 6
          local l1, l2 = formatTelemetry(boss, string.format("f%d roll=%d/16", hitStep, fadingCnt), "F1")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, cx, cy, isPortrait and 0.62 or 1.05, innerW, innerH,
            { subTag = string.format("F1 U-TURN f%d (%d ESCAMAS)", hitStep, fadingCnt), showHero = false })
          drawCellChrome(1, isPortrait and "1. F1 CASCATA" or "1. F1 CURVA EM U (ROLAGEM EM CASCATA)", l1, l2, nil)
        end

        -- Panel 2: Phase 1 progression strip t = 0.00 / 0.30 / 0.50 / 0.75
        renderStripPanel(2, 1,
          isPortrait and "2. F1 ROLL 0->.75" or "2. F1 PROGRESSAO (SIMETRIA DORSAL EM t=0.50)",
          "t=0.00 | 0.30 | 0.50 | 0.75", "PASSO UNICO (SEM FANTASMA)")

        -- Panel 3: Phase 2 SERPENT_RING live cascade (capture first tick with >= 4 rolling scales, up to 90f)
        do
          local ix, iy = cellOrigin(3)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, -185, 0, 1, 2)
          boss.hp = floor(boss.maxHp * 0.42); boss.ringCooldown = 0
          p.x, p.y = 0, 0
          apophis.startAttack(simW, p, boss, "SERPENT_RING", bossHazards, nil)
          local fadingCnt = 0
          local hitStep = 0
          local bestCnt = -1
          local bestStep = 1
          for step = 1, 90 do
            stepSim(simW, p, boss, simCam, 1)
            local c = countFadingSegs(boss)
            if c > bestCnt then
              bestCnt = c
              bestStep = step
            end
            if c >= 4 then
              fadingCnt = c
              hitStep = step
              break
            end
          end
          if hitStep == 0 then
            simW, p, boss, simCam = createSimContext("MAGE")
            forceReadyCombatState(boss, -185, 0, 1, 2)
            boss.hp = floor(boss.maxHp * 0.42); boss.ringCooldown = 0
            p.x, p.y = 0, 0
            apophis.startAttack(simW, p, boss, "SERPENT_RING", bossHazards, nil)
            stepSim(simW, p, boss, simCam, bestStep)
            fadingCnt = countFadingSegs(boss)
            hitStep = bestStep
          end
          local segs = boss.segments
          local cx = (segs[1].x + segs[10].x) * 0.5
          local cy = (segs[1].y + segs[10].y) * 0.5 - 6
          local l1, l2 = formatTelemetry(boss, string.format("f%d roll=%d/16", hitStep, fadingCnt), "F2")
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, cx, cy, isPortrait and 0.56 or 0.92, innerW, innerH,
            { subTag = string.format("RING f%d (%d ESCAMAS)", hitStep, fadingCnt), showHero = false })
          drawCellChrome(3, isPortrait and "3. F2 RING ROLL" or "3. F2 SERPENT_RING (ESPINHA + ESCAMAS)", l1, l2, nil)
        end

        -- Panel 4: Phase 2 progression strip t = 0.00 / 0.30 / 0.50 / 0.75
        renderStripPanel(4, 2,
          isPortrait and "4. F2 ROLL 0->.75" or "4. F2 PROGRESSAO (OBSIDIANA + ESMERALDA)",
          "t=0.00 | 0.30 | 0.50 | 0.75", "GEMAS + VEIA UNICA")

      else
        -- boss5_live_states_qa
        -- Panel 1: bossPhaseCinematic -> PHASE_TRANSITION f+2 (Double Ecdise)
        do
          local ix, iy = cellOrigin(1)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, 15, 10, -1, 1)
          boss.hp = floor(boss.maxHp * 0.42)
          boss.hasTransitionedP2 = false
          boss.cinematicCompletedPhase = 1
          p.x, p.y = -145, 45
          simCam.followTarget(boss.x, boss.y)
          stepSim(simW, p, boss, simCam, 164, { usePhaseCinematic = true })
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, 15, 10, 0.56, 316, 153,
            { subTag = string.format("CINE f164 m=%.2f", boss.morphProgress or 0), showHero = false })
          local preM = boss.morphProgress or 0
          stepSim(simW, p, boss, simCam, 3, { usePhaseCinematic = true })
          local l1b = string.format("%s +2f m=%.2f->%.2f", boss.actionState or "?", preM, boss.morphProgress or 0)
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, 15, 10, 0.56, 316, 153,
            { subTag = string.format("P_TRANS +2f m=%.2f", boss.morphProgress or 0), showHero = false })
          local _, l2b = formatTelemetry(boss, "+2f", nil)
          drawCellChrome(1, isPortrait and "1. DUPLA ECDISE" or "1. CINE -> PHASE_TRANSITION", l1b, l2b, "tb")
        end

        -- Panel 2: ACID_BILE_BARRAGE aiming down-left
        do
          local ix, iy = cellOrigin(2)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 70, -45, -1, 1)
          p.x, p.y = -110, 100
          boss.actionState = "BILE_WINDUP"
          boss.actionTimer = 1
          boss.maxActionTimer = 30
          boss.bileCount = 5
          boss.bileFired = 0
          boss.bileShotCd = 0
          boss.bileStage = 0
          boss.jawOpen = 0.90
          stepSim(simW, p, boss, simCam, 19)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, -10, 15, 0.62, 316, 308,
            { subTag = string.format("GLOBS=%d", boss.bileFired or 0), showHero = true })
          local l1, l2 = formatTelemetry(boss, "f19", nil)
          drawCellChrome(2, isPortrait and "2. BILE MIRA" or "2. ACID_BILE_BARRAGE (BAIXO-ESQ)", l1, l2, nil)
        end

        -- Panel 3: QUICKSAND_MAW live
        do
          local ix, iy = cellOrigin(3)
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 55, -20, -1, 1)
          p.x, p.y = -125, 55
          local ang = atan2(p.y - boss.y, p.x - boss.x)
          boss.angle = ang
          boss.facing = -1
          boss.actionState = "QUICKSAND_WINDUP"
          boss.actionTimer = 1
          boss.maxActionTimer = 22
          boss.quicksandStartHp = boss.hp
          boss.quicksandBreakThreshold = max(1, floor(boss.maxHp * 0.08 + 0.5))
          boss.quicksandDmgTaken = 0
          boss.quicksandBiteAcc = 0
          boss.quicksandSpiralAcc = 0
          boss.quicksandSpiralAng = ang
          boss.quicksandMaw = {
            active = true,
            x = boss.x + cos(ang) * 20,
            y = boss.y + sin(ang) * 14,
            radius = 250, biteRadius = 95,
            timer = 189, maxTimer = 189,
            progress = 0, breakProgress = 0,
            isPhase2 = false, windup = true,
          }
          stepSim(simW, p, boss, simCam, 15)
          boss.hp = boss.hp - floor(boss.maxHp * 0.045)
          stepSim(simW, p, boss, simCam, 35)
          local bp = (boss.quicksandMaw and boss.quicksandMaw.breakProgress) or 0
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, innerH, -10, 15, 0.54, 316, 308,
            { subTag = string.format("BRK=%.0f%%", bp * 100), showHero = true })
          local l1, l2 = formatTelemetry(boss, "f50", nil)
          drawCellChrome(3, isPortrait and "3. QUICKSAND" or "3. QUICKSAND_MAW LIVE", l1, l2, nil)
        end

        -- Panel 4: CATACLYSM_BREACH_STRIKE -> CATACLYSM_DIVE
        do
          local ix, iy = cellOrigin(4)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, 45, 25, -1, 2)
          p.x, p.y = -95, 55
          boss.actionState = "CATACLYSM_BREACH_STRIKE"
          boss.actionTimer = 5
          boss.maxActionTimer = 26
          boss.breachDidStrike = true
          boss.cataclysmBreachesLeft = 2
          boss.cataclysmCenterX, boss.cataclysmCenterY, boss.cataclysmRadius = 0, 0, 400
          boss.isCataclysmActive = true
          boss.desertCataclysm = { active = true, cx = 0, cy = 0, radius = 400, alpha = 1.0, stormPhase = 0.8, tickTimer = 0, isPhase2 = true }
          boss.craterA = { x = 45, y = 53, rx = 76, ry = 30, open = 1.0, targetOpen = 1.0 }
          stepSim(simW, p, boss, simCam, 3)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, 10, 0, 0.48, 316, 153,
            { subTag = "STRIKE f24", showHero = true })
          stepSim(simW, p, boss, simCam, 10)
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, 10, 0, 0.48, 316, 153,
            { subTag = "DIVE f+8", showHero = true })
          local l1b, l2b = formatTelemetry(boss, "f+8", nil)
          drawCellChrome(4, isPortrait and "4. CAT. DIVE" or "4. CATACLYSM_BREACH -> DIVE", l1b, l2b, "tb")
        end

        -- Panel 5: CATACLYSM_BURROW_REPOSITION -> CATACLYSM_LEAP midair
        do
          local ix, iy = cellOrigin(5)
          local simW, p, boss, simCam = createSimContext("MAGE")
          forceReadyCombatState(boss, 35, -10, -1, 2)
          p.x, p.y = -95, 75
          boss.actionState = "CATACLYSM_BREACH_STRIKE"
          boss.actionTimer = 1
          boss.maxActionTimer = 26
          boss.breachDidStrike = true
          boss.cataclysmBreachesLeft = 1
          boss.cataclysmCenterX, boss.cataclysmCenterY, boss.cataclysmRadius = 0, 20, 400
          boss.craterA = { x = 35, y = 18, rx = 76, ry = 30, open = 1.0, targetOpen = 1.0 }
          boss.isCataclysmActive = true
          boss.desertCataclysm = { active = true, cx = 0, cy = 20, radius = 400, alpha = 1.0, stormPhase = 1.2, tickTimer = 0, isPhase2 = true }
          stepSim(simW, p, boss, simCam, 27)
          renderSimIntoCanvas(simW, p, boss, ix, iy, innerW, topH, 70, -25, 0.44, 316, 153,
            { subTag = "REPOS f+12", showHero = true })
          stepSim(simW, p, boss, simCam, 33)
          local mcx = ((boss.leapStartX or 0) + (boss.leapLandX or 0)) * 0.5
          local mcy = ((boss.leapStartY or 0) + (boss.leapLandY or 0)) * 0.5 - 35
          renderSimIntoCanvas(simW, p, boss, ix, iy + topH + 2, innerW, botH, mcx, mcy, 0.44, 316, 153,
            { subTag = "LEAP p=0.50", showHero = true })
          local l1, l2 = formatTelemetry(boss, "f23", nil)
          drawCellChrome(5, isPortrait and "5. CAT. REPOS" or "5. CAT. REPOS -> LEAP", l1, l2, "tb")
        end

        -- Panels 6, 7, 8: DEATH_COLLAPSE real Beat 1 (f=24), Beat 2 (f=68), Beat 3 (f=104)
        do
          local simW, p, boss, simCam = createSimContext("KNIGHT")
          forceReadyCombatState(boss, 30, 15, -1, 2)
          if boss.craterA then boss.craterA.open = 0; boss.craterA.targetOpen = 0 end
          if boss.craterB then boss.craterB.open = 0; boss.craterB.targetOpen = 0 end
          p.x, p.y = -145, 70
          boss.hp = 0

          stepSim(simW, p, boss, simCam, 25)
          local ix6, iy6 = cellOrigin(6)
          renderSimIntoCanvas(simW, p, boss, ix6, iy6, innerW, innerH, 62, 4, 0.52, 316, 308,
            { subTag = "BEAT 1 (f=24)", showHero = true })
          local l1_6, l2_6 = formatTelemetry(boss, "f24", nil)
          drawCellChrome(6, isPortrait and "6. MORTE B1" or "6. DEATH_COLLAPSE B1", l1_6, l2_6, nil)

          stepSim(simW, p, boss, simCam, 44)
          local ix7, iy7 = cellOrigin(7)
          renderSimIntoCanvas(simW, p, boss, ix7, iy7, innerW, innerH, 62, 4, 0.52, 316, 308,
            { subTag = "BEAT 2 (f=68)", showHero = true })
          local l1_7, l2_7 = formatTelemetry(boss, "f68", nil)
          drawCellChrome(7, isPortrait and "7. MORTE B2" or "7. DEATH_COLLAPSE B2", l1_7, l2_7, nil)

          stepSim(simW, p, boss, simCam, 36)
          local ix8, iy8 = cellOrigin(8)
          renderSimIntoCanvas(simW, p, boss, ix8, iy8, innerW, innerH, 62, 4, 0.52, 316, 308,
            { subTag = "BEAT 3 (f=104)", showHero = true })
          local l1_8, l2_8 = formatTelemetry(boss, "f104", nil)
          drawCellChrome(8, isPortrait and "8. MORTE B3" or "8. DEATH_COLLAPSE B3", l1_8, l2_8, nil)
        end
      end
    end, debug.traceback)

    -- Always restore global state cleanly even if baking fails
    environment.setThemeImmediate(prevTheme)
    if shadowSystem.resize then shadowSystem.resize(w, h) end
    restoreCamState(globalCam, prevCamSnap)
    playerMod.reset("KNIGHT")
    lg.setCanvas(prevCanvas and { prevCanvas, stencil = true } or nil)
    lg.setShader(prevShader)
    lg.setBlendMode(prevBlend, prevAlphaMode)
    if prevSx then
      lg.setScissor(prevSx, prevSy, prevSw, prevSh)
    else
      lg.setScissor()
    end
    vg.reset()

    if not okBake then
      sheetCanvas:release()
      error("boss5 live QA bake failed: " .. tostring(errBake))
    end

    qa._boss5LiveCache = { scene = scene, w = w, h = h, sheetCanvas = sheetCanvas }
    lg.setColor(1, 1, 1, 1)
    lg.draw(sheetCanvas, 0, 0)
    vg.reset()
  end

  function qa.clearBoss2DeathMatrixCache()
    local c = qa._boss2DeathMatrixCache
    if c and c.sheetCanvas then
      c.sheetCanvas:release()
      c.sheetCanvas = nil
    end
    qa._boss2DeathMatrixCache = nil
  end

  function qa.drawBoss2DeathMatrix(w, h, deps)
    local vg = require("src.render.vg")
    local theme = require("src.ui.theme")
    local environment = require("src.render.environment")
    local graphicsQuality = require("src.core.graphicsQuality")
    local monoRenderer = require("src.render.bosses.abyssalMonolithRenderer")

    local qMode = graphicsQuality.getVisualQuality()
    local cache = qa._boss2DeathMatrixCache
    if cache and cache.w == w and cache.h == h and cache.qMode == qMode and cache.sheetCanvas then
      lg.setColor(1, 1, 1, 1)
      lg.draw(cache.sheetCanvas, 0, 0)
      vg.reset()
      return
    end
    qa.clearBoss2DeathMatrixCache()

    local isPortrait = (h > w)
    local cols = isPortrait and 2 or 3
    local rows = isPortrait and 3 or 2
    local pad = isPortrait and 6 or 8
    local headerH = isPortrait and 22 or 26
    local cellW = floor((w - pad * (cols + 1)) / cols)
    local cellH = floor((h - pad * (rows + 1)) / rows)
    local innerH = cellH - headerH

    local titleFont = theme.font("cinzel", isPortrait and 6.8 or 10.0, 700)
    local tagFont = theme.font("outfit", isPortrait and 6.4 or 8.2, 700)
    local C = theme.C

    local panels = {
      { ef =  31, sp = 3, theme = "MONOLITH",  title = isPortrait and "1. ATO 1 · 31F · ELOS"   or "1. ATO 1 · 31F — CORRENTES" },
      { ef =  59, sp = 2, theme = "MONOLITH",  title = isPortrait and "2. ATO 1 · 59F · TRINCA" or "2. ATO 1 · 59F — TRINCA" },
      { ef = 166, sp = 1, theme = "MONOLITH",  title = isPortrait and "3. ATO 2 · 166F · ASAS"  or "3. ATO 2 · 166F — 6 ASAS E MAOS" },
      { ef = 239, sp = 2, theme = "MONOLITH",  title = isPortrait and "4. ATO 3 · 239F · PULSO" or "4. ATO 3 · 239F — ULTIMO PULSO" },
      { ef = 316, sp = 2, theme = "MONOLITH",  title = isPortrait and "5. ATO 4 · 316F · REC."  or "5. ATO 4 · 316F — RECOLHIMENTO" },
      { ef = 428, sp = 1, theme = "HIGHLANDS", title = isPortrait and "6. ATO 4 · 428F · NEV."  or "6. ATO 4 · 428F — HIGHLANDS" },
    }
    local monoDeath = require("src.render.bosses.abyssalMonolithDeath")

    local prevCanvas = lg.getCanvas()
    local prevShader = lg.getShader()
    local prevBlend, prevAlphaMode = lg.getBlendMode()
    local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
    local prevTheme = environment.getTheme()
    local prevCamSnap = saveCamState(deps and deps.cam)

    local sheetCanvas = lg.newCanvas(w, h, { msaa = 0, dpiscale = 1 })
    local tmpCanvas = lg.newCanvas(cellW, innerH, { msaa = 0, dpiscale = 1 })

    local okBake, errBake = xpcall(function()
      environment.setThemeImmediate("MONOLITH")
      local dummyWorld = { arenaTheme = "MONOLITH", frameCount = 120 }
      local dummyPlayer = { x = 0, y = 400, facing = 1 }
      local dummyBoss = {
        id = 1, bossId = 2, x = 0, y = 0, facing = -1, hp = 0, maxHp = 1000,
        actionState = "DEATH_COLLAPSE", deathMaxTimer = 450, deathTimer = 450,
        deathProgress = 0, defeatProgress = 0, deathStartPhase = 3, deathSeed = 2026,
        deathPoolsLaid = true, deathSkipping = false, isTargetable = false, isVulnerable = false,
        titleTimer = 0, orbitals = {}, pillars = {}, thermalVents = {},
        deathMist = { active = true, intensity = 0, spread = 0, coldBlend = 0, seed = 2026 },
        deathLitocistos = {
          { relX =    0, relY = -114 },
          { relX = -102, relY =   48 },
          { relX =  104, relY =   44 },
        },
      }
      dummyWorld.currentBoss = dummyBoss
      local pZoom = isPortrait and 0.44 or 0.72
      local pcam = makePanelCam(0, 6, cellW, innerH, pZoom)

      lg.setCanvas({ sheetCanvas, stencil = true })
      lg.origin()
      lg.setScissor()
      lg.clear(0.03, 0.035, 0.05, 1)

      for i = 1, #panels do
        local pn = panels[i]
        local col = (i - 1) % cols
        local row = floor((i - 1) / cols)
        local cx = pad + col * (cellW + pad)
        local cy = pad + row * (cellH + pad)

        local pTheme = pn.theme or "MONOLITH"
        environment.setThemeImmediate(pTheme)
        dummyWorld.arenaTheme = pTheme
        dummyBoss.deathStartPhase = pn.sp
        dummyBoss.deathProgress = pn.ef / 450
        dummyBoss.defeatProgress = dummyBoss.deathProgress
        dummyBoss.deathTimer = 450 - pn.ef
        local dm = dummyBoss.deathMist
        if pn.ef <= 79 then dm.intensity = 0; dm.spread = 0; dm.coldBlend = 0
        elseif pn.ef <= 180 then local u = (pn.ef - 79) / 101; u = u * u * (3 - 2 * u); dm.intensity = 0.12 * u; dm.spread = 0.18 * u; dm.coldBlend = 0.14 * u
        elseif pn.ef <= 281 then local u = (pn.ef - 180) / 101; u = u * u * (3 - 2 * u); dm.intensity = 0.12 + 0.14 * u; dm.spread = 0.18 + 0.20 * u; dm.coldBlend = 0.14 + 0.24 * u
        elseif pn.ef < 322 then local u = (pn.ef - 281) / 41; u = u * u * (3 - 2 * u); dm.intensity = 0.26 + 0.18 * u; dm.spread = 0.38 + 0.24 * u; dm.coldBlend = 0.38 + 0.26 * u
        elseif pn.ef < 356 then local u = (pn.ef - 322) / 34; u = u * u * (3 - 2 * u); dm.intensity = 0.44 + 0.56 * u; dm.spread = 0.62 + 0.38 * u; dm.coldBlend = 0.64 + 0.28 * u
        elseif pn.ef <= 404 then dm.intensity = 1.0; dm.spread = 1.0; dm.coldBlend = 0.96
        else local u = math.max(0, math.min(1, (pn.ef - 404) / 46)); u = u * u * (3 - 2 * u); dm.intensity = 1.0 - u; dm.spread = 1.0; dm.coldBlend = 1.0 end
        dummyBoss.deathBeatChainSnap = (pn.ef >= 22)
        dummyBoss.deathBeatEyeCrack = (pn.ef >= 52)
        dummyBoss.deathBeatHandsDrop = (pn.ef >= 92)
        dummyBoss.deathBeatWingsT1 = (pn.ef >= 116)
        dummyBoss.deathBeatWingsT2 = (pn.ef >= 138)
        dummyBoss.deathBeatWingsT3 = (pn.ef >= 160)
        dummyBoss.deathBeatReliquarySlam = (pn.ef >= 198)
        dummyBoss.deathBeatLastPulse = (pn.ef >= 238)
        dummyBoss.deathBeatSeal = (pn.ef >= 286)
        dummyBoss.deathBeatMistPeak = (pn.ef >= 358)
        dummyBoss.deathBeatFinalShut = (pn.ef >= 384)

        -- Render arena + DEATH_COLLAPSE boss + screen mist into isolated cell canvas
        lg.setScissor()
        lg.setCanvas({ tmpCanvas, stencil = true })
        lg.origin()
        lg.clear(0.05, 0.06, 0.08, 1)
        lg.setShader()
        lg.setBlendMode("alpha", "alphamultiply")
        vg.reset()
        pcam.applyLatchedWorldTransform()
        environment.render(pcam, 120, dummyPlayer, dummyBoss)
        monoRenderer.draw(dummyBoss, 120, dummyWorld)
        vg.reset()
        pcam.popWorldTransform()
        if dm.intensity > 0.01 then
          monoDeath.drawScreenMist(dummyWorld, dummyPlayer, pcam, cellW, innerH, 120)
        end

        -- Blit cell onto sheetCanvas with crisp Neo-Arcana chrome
        lg.setScissor()
        lg.setCanvas({ sheetCanvas, stencil = true })
        lg.origin()
        lg.setBlendMode("alpha", "alphamultiply")
        lg.setColor(1, 1, 1, 1)
        lg.draw(tmpCanvas, cx, cy + headerH)

        lg.setColor(0.05, 0.06, 0.08, 0.96)
        lg.rectangle("fill", cx, cy, cellW, headerH)
        lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.72)
        lg.setLineWidth(1.2)
        lg.rectangle("line", cx, cy, cellW, cellH)
        lg.line(cx, cy + headerH, cx + cellW, cy + headerH)

        lg.setFont(titleFont)
        lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        lg.printf(pn.title, cx + 6, cy + (headerH - titleFont:getHeight()) * 0.5, cellW - (isPortrait and 42 or 58), "left")

        lg.setFont(tagFont)
        lg.setColor(0.76, 0.82, 0.90, 0.90)
        lg.printf(string.upper(qMode), cx + cellW - (isPortrait and 36 or 52), cy + (headerH - tagFont:getHeight()) * 0.5, isPortrait and 30 or 46, "right")
      end
    end, debug.traceback)

    tmpCanvas:release()
    environment.setThemeImmediate(prevTheme)
    restoreCamState(deps and deps.cam, prevCamSnap)
    lg.setCanvas(prevCanvas and { prevCanvas, stencil = true } or nil)
    lg.setShader(prevShader)
    lg.setBlendMode(prevBlend, prevAlphaMode)
    if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
    vg.reset()

    if not okBake then
      sheetCanvas:release()
      error("boss2 death matrix bake failed: " .. tostring(errBake))
    end

    qa._boss2DeathMatrixCache = { w = w, h = h, qMode = qMode, sheetCanvas = sheetCanvas }
    lg.setColor(1, 1, 1, 1)
    lg.draw(sheetCanvas, 0, 0)
    vg.reset()
  end

  function qa.clearBoss2PropsCache()
    local c = qa._boss2PropsCache
    if c and c.sheetCanvas then
      c.sheetCanvas:release()
      c.sheetCanvas = nil
    end
    qa._boss2PropsCache = nil
  end

  function qa.drawBoss2PropsSheet(scene, w, h, deps)
    local vg = require("src.render.vg")
    local theme = require("src.ui.theme")
    local environment = require("src.render.environment")
    local graphicsQuality = require("src.core.graphicsQuality")
    local shadowSystem = require("src.render.shadowSystem")
    local hordeRenderer = require("src.render.hordeRenderer")
    local hazardsRenderer = require("src.render.hazardsRenderer")
    local pickupsRenderer = require("src.render.pickupsRenderer")
    local playerRenderer = require("src.render.playerRenderer")
    local monolith = require("src.entities.bosses.abyssalMonolith")

    local qMode = graphicsQuality.getVisualQuality()
    local cache = qa._boss2PropsCache
    if cache and cache.scene == scene and cache.w == w and cache.h == h and cache.qMode == qMode and cache.sheetCanvas then
      lg.setColor(1, 1, 1, 1)
      lg.draw(cache.sheetCanvas, 0, 0)
      vg.reset()
      return
    end
    qa.clearBoss2PropsCache()

    local worldMod = deps.worldMod
    local playerMod = deps.playerMod
    local spawner = deps.spawner
    local combat = deps.combat
    local bossHazards = deps.bossHazards
    local C = theme.C

    local isPortrait = (h > w)
    local cols, rows = 2, 2
    local cellW = floor(w / cols)
    local cellH = floor(h / rows)
    local border = 2
    local headerH = isPortrait and 16 or 20
    local footerH = isPortrait and 24 or 28
    local innerW = cellW - border * 2
    local innerH = cellH - border * 2 - headerH - footerH

    local titleFont = theme.font("cinzel", isPortrait and 6.8 or 8.2, 700)
    local footFont = theme.font("outfit", isPortrait and 6.4 or 7.6, 700)
    local subTagFont = theme.font("outfit", isPortrait and 6.4 or 7.4, 700)
    local overlayFont = theme.font("outfit", 10, 700)

    local prevCanvas = lg.getCanvas()
    local prevShader = lg.getShader()
    local prevBlend, prevAlphaMode = lg.getBlendMode()
    local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
    local prevTheme = environment.getTheme()
    local prevCamSnap = saveCamState(deps and deps.cam)

    local sheetCanvas = lg.newCanvas(w, h, { msaa = 0, dpiscale = 1 })

    local function createMonoCtx(heroKey)
      math.randomseed(133742)
      local simW = worldMod.new({ arenaTheme = "MONOLITH", sandboxMode = true })
      simW.bossMode = true
      simW.bossIndex = 3
      simW.frameCount = 45
      playerMod.reset(heroKey or "KNIGHT")
      local p = playerMod.player
      p.x, p.y = -130, 30
      p.vx, p.vy = 0, 0
      p.facing = 1
      p.iFrames = 999999; p.bossIFrames = 999999; p.hp = p.maxHp
      p.orbitals = 0; p.auraLvl = 0
      local simCam = makePanelCam(0, 0, innerW, innerH, 0.72)
      local boss = spawner.spawnBoss(simW, p, 2, nil, simCam, combat)
      boss.x, boss.y, boss.facing = 10, 10, -1
      boss.titleTimer = 0
      monolith.init(boss, simW)
      boss.isPhase3 = false; boss.isEnraged = false; boss.hasTransitionedP2 = false
      boss.actionState = "CHASE"; boss.actionTimer = 0; boss.skillCooldown = 9999
      boss.isTargetable = true; boss.isVulnerable = false
      local gcMod = package.loaded["src.render.groundCracks"] or require("src.render.groundCracks")
      if gcMod and gcMod.clearGroundCraters then gcMod.clearGroundCraters() end
      return simW, p, boss, simCam
    end

    local function makeQaPillar(x, y, hpFrac, eruptT, resT, flashT, seed)
      local mhp = 1800
      return {
        x = x, y = y, radius = 28,
        hp = floor(mhp * (hpFrac or 1.0) + 0.5), maxHp = mhp,
        life = 620, maxLife = 720,
        eruptTimer = eruptT or 0, eruptMaxTimer = 16,
        riseProg = eruptT and math.min(1, math.max(0, 1 - eruptT / 16)) or 1.0,
        hitFlash = flashT or 0, resonateTimer = resT or 0,
        seed = seed or 1.3,
      }
    end

    local function cellOrigin(idx)
      local col = (idx - 1) % cols
      local row = floor((idx - 1) / cols)
      return col * cellW + border, row * cellH + border + headerH
    end

    local function drawChrome(idx, titleText, footL, footR)
      local col = (idx - 1) % cols
      local row = floor((idx - 1) / cols)
      local cx, cy = col * cellW, row * cellH
      lg.setScissor()
      lg.setCanvas({ sheetCanvas, stencil = true })
      lg.origin()
      lg.setShader()
      lg.setBlendMode("alpha", "alphamultiply")
      lg.setColor(0.05, 0.04, 0.07, 0.96)
      lg.rectangle("fill", cx, cy, cellW, headerH)
      lg.rectangle("fill", cx, cy + cellH - footerH, cellW, footerH)
      lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.72)
      lg.setLineWidth(1.2)
      lg.rectangle("line", cx + 1, cy + 1, cellW - 2, cellH - 2)
      lg.line(cx, cy + headerH, cx + cellW, cy + headerH)
      lg.line(cx, cy + cellH - footerH, cx + cellW, cy + cellH - footerH)
      lg.setFont(titleFont)
      lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
      lg.printf(titleText, cx + 8, cy + (headerH - titleFont:getHeight()) * 0.5, cellW - 58, "left")
      lg.setFont(footFont)
      lg.setColor(0.86, 0.88, 0.94, 0.92)
      lg.printf(string.upper(qMode), cx + cellW - 52, cy + (headerH - footFont:getHeight()) * 0.5, 44, "right")
      lg.printf(footL or "", cx + 8, cy + cellH - footerH + (footerH - footFont:getHeight()) * 0.5, cellW * 0.52, "left")
      lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
      lg.printf(footR or "", cx + cellW * 0.45, cy + cellH - footerH + (footerH - footFont:getHeight()) * 0.5, cellW * 0.55 - 8, "right")
    end

    local function renderMonoPanel(simW, p, boss, dstX, dstY, centerX, centerY, baseZoom, subTag)
      local pcam = makePanelCam(centerX, centerY, innerW, innerH, baseZoom)
      local fc = simW.frameCount or 45
      local tmp = lg.newCanvas(innerW, innerH, { msaa = 0, dpiscale = 1 })
      lg.setScissor()
      lg.setCanvas({ tmp, stencil = true })
      lg.origin()
      lg.clear(0.05, 0.04, 0.06, 1)
      lg.setShader()
      lg.setBlendMode("alpha", "alphamultiply")
      vg.reset()

      pcam.applyLatchedWorldTransform()
      environment.render(pcam, fc, p, boss)
      local gcMod = package.loaded["src.render.groundCracks"] or require("src.render.groundCracks")
      if gcMod and gcMod.drawGroundCraters then
        vg.reset()
        gcMod.drawGroundCraters(pcam.x - 120, pcam.x + pcam.camViewW + 120, pcam.y - 120, pcam.y + pcam.camViewH + 120)
      end
      vg.reset()
      pcam.popWorldTransform()

      if graphicsQuality.getShadowMode() == "silhouette" and shadowSystem.isReady() then
        local okS = pcall(shadowSystem.render, simW, p, pcam, fc, nil)
        if not okS then lg.setShader(); lg.setBlendMode("alpha", "alphamultiply") end
        lg.setScissor()
        lg.setCanvas({ tmp, stencil = true })
        lg.origin()
        vg.reset()
      end

      pcam.applyLatchedWorldTransform()
      vg.reset()
      hazardsRenderer.drawGroundHazards(simW, fc, pcam)
      vg.reset()
      local drawPFn = function()
        vg.reset()
        playerRenderer.drawPlayerCharacter(p, p.characterKey or "KNIGHT", fc, simW.bullets, false, false, false, 0, 0)
        vg.reset()
      end
      hordeRenderer.draw(simW, p, pcam, fc, { theme = "MONOLITH", drawPlayerFn = drawPFn, playerOnly = true })
      vg.reset()
      hazardsRenderer.drawProjectiles(simW, fc, p)
      vg.reset()
      pickupsRenderer.drawOverlayFX(simW, overlayFont)
      vg.reset()
      pcam.popWorldTransform()

      if subTag and subTag ~= "" then
        local tw = subTagFont:getWidth(subTag) + 12
        local th = isPortrait and 13 or 16
        vg.setFillColor(0.04, 0.03, 0.06, 0.88)
        vg.fillRect(8, 8, tw, th)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.82)
        vg.setLineWidth(1.0)
        vg.strokeRect(8, 8, tw, th)
        lg.setFont(subTagFont)
        lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        lg.print(subTag, 14, 8 + (th - subTagFont:getHeight()) * 0.5)
        vg.reset()
      end

      lg.setScissor()
      lg.setCanvas({ sheetCanvas, stencil = true })
      lg.origin()
      lg.setShader()
      lg.setBlendMode("alpha", "alphamultiply")
      lg.setColor(1, 1, 1, 1)
      lg.draw(tmp, dstX, dstY)
      tmp:release()
    end

    local okBake, errBake = xpcall(function()
      environment.setThemeImmediate("MONOLITH")
      lg.setCanvas({ sheetCanvas, stencil = true })
      lg.clear(0.03, 0.03, 0.05, 1)

      -- Q1: P1 seed variation + WINDUP_PILLARS + mid-rise eruption
      do
        local ix, iy = cellOrigin(1)
        local simW, p, boss = createMonoCtx("KNIGHT")
        boss.x, boss.y = 55, 8
        p.x, p.y = -215, 25
        boss.actionState = "WINDUP_PILLARS"; boss.actionTimer = 18; boss.maxActionTimer = 42
        boss.pendingPillars = { { x = -115, y = 78 } }
        boss.pillars = {
          makeQaPillar(-145, -35, 1.0, 0, 0, 0, 0.8),
          makeQaPillar(-42, -55, 1.0, 12, 0, 0, 2.3),
          makeQaPillar(165, 32, 1.0, 0, 0, 0, 4.1),
        }
        renderMonoPanel(simW, p, boss, ix, iy, -8, 12, isPortrait and 0.44 or 0.72, "P1 SEED + WINDUP + ERUPCAO")
        drawChrome(1, "1. P1 VARIACAO & ERUPCAO", "WINDUP 2.5D + RISE=0.58/1.0", "h=58..70px · lean por seed")
      end

      -- Q2: P2 progressive cracks (100% / 60% / 30%) + 2.5D elliptical resonance
      do
        local ix, iy = cellOrigin(2)
        local simW, p, boss = createMonoCtx("MAGE")
        boss.x, boss.y = 75, 0
        boss.hasTransitionedP2 = true; boss.isEnraged = true
        boss.hp = floor(boss.maxHp * 0.46)
        p.x, p.y = -188, 92
        boss.pillars = {
          makeQaPillar(-170, -30, 1.00, 0, 0, 0, 1.2),
          makeQaPillar(-65,  -42, 0.60, 0, 45, 0, 2.9),
          makeQaPillar(-105,  72, 0.30, 0, 45, 0, 4.4),
        }
        renderMonoPanel(simW, p, boss, ix, iy, -45, 18, isPortrait and 0.44 or 0.72, "P2 DANO + RESSONANCIA 2.5D")
        drawChrome(2, "2. P2 RACHADURAS & RESSONANCIA", "HP=100% / 60% / 30%", "elipse 2.5D sem estourar pedra")
      end

      -- Q3: Y-Sorting (hero behind upper pillar, lower pillar in front of boss hand) + hitFlash
      do
        local ix, iy = cellOrigin(3)
        local simW, p, boss = createMonoCtx("KNIGHT")
        boss.x, boss.y = 35, 12
        p.x, p.y = -82, -52
        boss.pillars = {
          makeQaPillar(-98, -28, 0.85, 0, 0, 0, 1.9),
          makeQaPillar(-46, 108, 0.78, 0, 0, 0, 3.3),
          makeQaPillar(145, -18, 0.62, 0, 0, 5, 0.4),
        }
        renderMonoPanel(simW, p, boss, ix, iy, -12, 18, isPortrait and 0.44 or 0.74, "Y-SORTING + HITFLASH")
        drawChrome(3, "3. Y-SORTING & ABSORCAO", "heroi atras / pilar a frente", "hitFlash facetado")
      end

      -- Q4: CHARGING crash -> PILLAR_REMAIN + 6 radial shards + PILLAR_STAGGER
      do
        local ix, iy = cellOrigin(4)
        local simW, p, boss = createMonoCtx("KNIGHT")
        boss.x, boss.y = 85, 10
        p.x, p.y = -188, 42
        boss.hasTransitionedP2 = true; boss.isEnraged = true
        boss.hp = floor(boss.maxHp * 0.44)
        boss.actionState = "PILLAR_STAGGER"; boss.actionTimer = 38; boss.maxActionTimer = 45
        boss.damageTakenMult = 1.25; boss.bodySquashX = 1.18; boss.bodySquashY = 0.82; boss.bodyDropY = 12
        boss.pillarBurstX = -92; boss.pillarBurstY = 30; boss.pillarBurstTimer = 14; boss.pillarBurstMax = 18
        boss.pillars = {}
        monolith.spawnPillarRemain(boss, -92, 30, 28, true, false, true, 1.7)
        if bossHazards and bossHazards.addShockwave then
          bossHazards.addShockwave(simW, { x = -92, y = 38, radius = 64, maxRadius = 175, speed = 9.0, damage = 0, aspectY = 0.62, thickness = 3.0, color = "#ffd272", colorRgb = "255, 210, 114" })
        end
        for k = 0, 5 do
          local ang = k * (math.pi * 2 / 6) + 0.25
          simW.enemyBullets[#simW.enemyBullets + 1] = {
            x = -92 + math.cos(ang) * 58, y = 30 + math.sin(ang) * 58,
            vx = math.cos(ang) * 3.6, vy = math.sin(ang) * 3.6, angle = ang,
            radius = 6.5, dmg = 28, damage = 28, life = 190, color = "#e67e22",
            kind = "OBSIDIAN_SHARD", bulletType = "OBSIDIAN_SHARD",
            spinSpeed = (k % 2 == 0) and 0.16 or -0.16,
            isBoss = true, isBossProjectile = true, bossId = 2, owner = boss,
            fromPillarShard = true,
          }
        end
        local gcMod = package.loaded["src.render.groundCracks"] or require("src.render.groundCracks")
        if gcMod and gcMod.addGroundCrater then
          gcMod.addGroundCrater(-92, 42, 0, 68, 2, false, 0)
        end
        renderMonoPanel(simW, p, boss, ix, iy, -4, 16, isPortrait and 0.44 or 0.72, "CRASH -> DESTROCO + STAGGER")
        drawChrome(4, "4. CHARGING CRASH -> STAGGER", "REMAIN=1 · SHARDS=6 · +25%", "shockwave decorativa 0 dmg")
      end
    end, debug.traceback)

    environment.setThemeImmediate(prevTheme)
    restoreCamState(deps and deps.cam, prevCamSnap)
    lg.setCanvas(prevCanvas and { prevCanvas, stencil = true } or nil)
    lg.setShader(prevShader)
    lg.setBlendMode(prevBlend, prevAlphaMode)
    if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
    vg.reset()

    if not okBake then
      sheetCanvas:release()
      error("boss2 props sheet bake failed: " .. tostring(errBake))
    end

    qa._boss2PropsCache = { scene = scene, w = w, h = h, qMode = qMode, sheetCanvas = sheetCanvas }
    lg.setColor(1, 1, 1, 1)
    lg.draw(sheetCanvas, 0, 0)
    vg.reset()
  end
end

return qa
