-- Internationalization loader & formatter for pt-BR, en, es, fr (1,638 keys each).
local json = require("src.core.json")

local i18n = {}

local LANGUAGES = {
  { code = "pt-BR", label = "Português", short = "PT" },
  { code = "en", label = "English", short = "EN" },
  { code = "es", label = "Español", short = "ES" },
  { code = "fr", label = "Français", short = "FR" }
}

local THOUSAND_SEP = {
  ["pt-BR"] = ".",
  en = ",",
  es = ".",
  fr = " "
}

local DECIMAL_SEP = {
  ["pt-BR"] = ",",
  en = ".",
  es = ",",
  fr = ","
}

local catalogs = {}
local keyCounts = {}
local currentLang = "pt-BR"
local listeners = {}

function i18n.init(initialLang)
  for _, info in ipairs(LANGUAGES) do
    local path = "assets/data/i18n_" .. info.code .. ".json"
    local raw = love.filesystem.read(path)
    assert(raw, "Missing i18n catalog: " .. path)
    local tbl = json.decode(raw)
    catalogs[info.code] = tbl
    local count = 0
    for _ in pairs(tbl) do count = count + 1 end
    keyCounts[info.code] = count
  end
  if initialLang and catalogs[initialLang] then
    currentLang = initialLang
  else
    currentLang = "pt-BR"
  end
end

function i18n.onChange(cb)
  if type(cb) == "function" then
    listeners[#listeners + 1] = cb
  end
end

function i18n.getLanguages()
  return LANGUAGES
end

function i18n.getLanguage()
  return currentLang
end

function i18n.setLanguage(lang)
  if catalogs[lang] then
    local changed = (currentLang ~= lang)
    currentLang = lang
    if changed then
      for i = 1, #listeners do
        listeners[i](lang)
      end
    end
    return true
  end
  return false
end

function i18n.getKeyCount(lang)
  return keyCounts[lang or currentLang] or 0
end

function i18n.formatNumber(n, decimals)
  if type(n) ~= "number" or n ~= n then return tostring(n or 0) end
  local tSep = THOUSAND_SEP[currentLang] or "."
  local dSep = DECIMAL_SEP[currentLang] or ","
  local neg = n < 0
  if neg then n = -n end

  local intPart, fracPart
  if decimals and decimals > 0 then
    local formatted = string.format("%." .. decimals .. "f", n)
    intPart, fracPart = formatted:match("^(%d+)%.(%d+)$")
  elseif decimals == nil and math.abs(n - math.floor(n + 0.5)) > 1e-4 then
    local formatted = string.format("%.2f", n):gsub("0+$", "")
    local iP, fP = formatted:match("^(%d+)%.(%d+)$")
    if iP then
      intPart, fracPart = iP, fP
    else
      intPart = string.format("%.0f", math.floor(n + 0.5))
    end
  else
    intPart = string.format("%.0f", math.floor(n + 0.5))
  end

  local rev = intPart:reverse():gsub("(%d%d%d)", "%1" .. tSep):reverse()
  if rev:sub(1, #tSep) == tSep then
    rev = rev:sub(#tSep + 1)
  end
  local out = (neg and "-" or "") .. rev
  if fracPart then
    out = out .. dSep .. fracPart
  end
  return out
end

local function resolvePluralKey(cat, key, count)
  if count == 0 and cat[key .. ".zero"] ~= nil then
    return cat[key .. ".zero"]
  end
  local isOne
  if currentLang == "fr" or currentLang == "pt-BR" then
    isOne = (count == 0 or count == 1)
  else
    isOne = (count == 1)
  end
  if isOne and cat[key .. ".one"] ~= nil then
    return cat[key .. ".one"]
  end
  if not isOne and cat[key .. ".other"] ~= nil then
    return cat[key .. ".other"]
  end
  return cat[key]
end

function i18n.t(key, params)
  local cat = catalogs[currentLang] or catalogs["pt-BR"]
  local fallback = catalogs["pt-BR"]
  local str

  if params and type(params.count) == "number" then
    str = resolvePluralKey(cat, key, params.count)
    if str == nil and fallback then
      str = resolvePluralKey(fallback, key, params.count)
    end
  else
    str = cat[key]
    if str == nil and fallback then str = fallback[key] end
  end

  if str == nil then return key end
  if not params then return str end

  return (str:gsub("{([%w_]+)}", function(token)
    local val = params[token]
    if val == nil then return "{" .. token .. "}" end
    if type(val) == "number" then
      return i18n.formatNumber(val)
    end
    return tostring(val)
  end))
end

return i18n
