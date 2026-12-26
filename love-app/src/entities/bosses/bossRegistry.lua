-- Unified Boss Dispatcher & Gothic Boss Title Banner Overlay (1..5)

local vampireLord = require("src.entities.bosses.vampireLord")
local abyssalMonolith = require("src.entities.bosses.abyssalMonolith")
local supremeReaper = require("src.entities.bosses.supremeReaper")
local abyssSovereign = require("src.entities.bosses.abyssSovereign")
local apophis = require("src.entities.bosses.apophis")
local bossBanners = require("src.render.bosses.bossBanners")

local M = {}

local min = math.min
local max = math.max

local MODULES = {
  [1] = vampireLord,
  [2] = abyssalMonolith,
  [3] = supremeReaper,
  [4] = abyssSovereign,
  [5] = apophis,
}

function M.getBossModule(bossId)
  return MODULES[bossId] or vampireLord
end

function M.getConfig(bossId)
  return M.getBossModule(bossId).CONFIG
end

function M.initBoss(boss, world)
  local mod = M.getBossModule(boss.bossId)
  return mod.init(boss, world)
end

function M.updateBoss(world, player, boss, dt60, combat, bossHazards, audioMod, cam)
  local mod = M.getBossModule(boss.bossId)
  return mod.update(world, player, boss, dt60, combat, bossHazards, audioMod, cam)
end

function M.drawBoss(boss, frameCount, world)
  local mod = M.getBossModule(boss.bossId)
  return mod.draw(boss, frameCount, world)
end

-- Screen-space Boss Intro Title Banner (1:1 fade-wing banners per boss)
function M.drawBossTitleBanner(boss, _fonts, viewW, viewH, frameCount, opts)
  return bossBanners.drawBossTitleBanner(boss, viewW, viewH, frameCount, opts)
end

M.drawWaveAnnouncement = bossBanners.drawWaveAnnouncement

return M
