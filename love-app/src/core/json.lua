-- Pure LuaJIT JSON encoder/decoder with full UTF-8 and \uXXXX surrogate-pair support.
local json = {}

local floor = math.floor
local char = string.char
local byte = string.byte
local sub = string.sub
local find = string.find
local concat = table.concat
local format = string.format

local function encodeUtf8(cp)
  if cp <= 0x7F then
    return char(cp)
  elseif cp <= 0x7FF then
    return char(0xC0 + floor(cp / 0x40), 0x80 + (cp % 0x40))
  elseif cp <= 0xFFFF then
    return char(
      0xE0 + floor(cp / 0x1000),
      0x80 + (floor(cp / 0x40) % 0x40),
      0x80 + (cp % 0x40)
    )
  elseif cp <= 0x10FFFF then
    return char(
      0xF0 + floor(cp / 0x40000),
      0x80 + (floor(cp / 0x1000) % 0x40),
      0x80 + (floor(cp / 0x40) % 0x40),
      0x80 + (cp % 0x40)
    )
  end
  return "?"
end

local escapeMap = {
  ['"'] = '"',
  ['\\'] = '\\',
  ['/'] = '/',
  ['b'] = '\b',
  ['f'] = '\f',
  ['n'] = '\n',
  ['r'] = '\r',
  ['t'] = '\t'
}

local function skipWs(str, pos)
  local _, nextPos = find(str, "^[ \t\r\n]*", pos)
  return (nextPos or pos - 1) + 1
end

local decodeValue

local function decodeString(str, pos)
  pos = pos + 1 -- skip opening quote
  local out = {}
  local start = pos
  local len = #str
  while pos <= len do
    local b = byte(str, pos)
    if b == 34 then -- '"'
      out[#out + 1] = sub(str, start, pos - 1)
      return concat(out), pos + 1
    elseif b == 92 then -- '\'
      if pos > start then
        out[#out + 1] = sub(str, start, pos - 1)
      end
      local esc = sub(str, pos + 1, pos + 1)
      if esc == "u" then
        local hex = sub(str, pos + 2, pos + 5)
        local cp = tonumber(hex, 16)
        if not cp then error("Invalid \\uXXXX escape at " .. pos) end
        pos = pos + 6
        if cp >= 0xD800 and cp <= 0xDBFF and sub(str, pos, pos + 1) == "\\u" then
          local lo = tonumber(sub(str, pos + 2, pos + 5), 16)
          if lo and lo >= 0xDC00 and lo <= 0xDFFF then
            cp = 0x10000 + (cp - 0xD800) * 0x400 + (lo - 0xDC00)
            pos = pos + 6
          end
        end
        out[#out + 1] = encodeUtf8(cp)
      else
        local mapped = escapeMap[esc]
        if not mapped then error("Invalid escape \\" .. esc .. " at " .. pos) end
        out[#out + 1] = mapped
        pos = pos + 2
      end
      start = pos
    else
      pos = pos + 1
    end
  end
  error("Unterminated JSON string")
end

local function decodeNumber(str, pos)
  local s, e = find(str, "^-?%d+%.?%d*[eE]?[+-]?%d*", pos)
  if not s then error("Invalid number at " .. pos) end
  local num = tonumber(sub(str, s, e))
  if not num then error("Invalid number literal at " .. pos) end
  return num, e + 1
end

local function decodeArray(str, pos)
  pos = skipWs(str, pos + 1)
  local arr = {}
  if byte(str, pos) == 93 then -- ']'
    return arr, pos + 1
  end
  local idx = 1
  while true do
    local val
    val, pos = decodeValue(str, pos)
    arr[idx] = val
    idx = idx + 1
    pos = skipWs(str, pos)
    local b = byte(str, pos)
    if b == 93 then
      return arr, pos + 1
    elseif b == 44 then
      pos = skipWs(str, pos + 1)
    else
      error("Expected ',' or ']' in array at " .. pos)
    end
  end
end

local function decodeObject(str, pos)
  pos = skipWs(str, pos + 1)
  local obj = {}
  if byte(str, pos) == 125 then -- '}'
    return obj, pos + 1
  end
  while true do
    if byte(str, pos) ~= 34 then
      error("Expected string key in object at " .. pos)
    end
    local key, val
    key, pos = decodeString(str, pos)
    pos = skipWs(str, pos)
    if byte(str, pos) ~= 58 then
      error("Expected ':' in object at " .. pos)
    end
    pos = skipWs(str, pos + 1)
    val, pos = decodeValue(str, pos)
    obj[key] = val
    pos = skipWs(str, pos)
    local b = byte(str, pos)
    if b == 125 then
      return obj, pos + 1
    elseif b == 44 then
      pos = skipWs(str, pos + 1)
    else
      error("Expected ',' or '}' in object at " .. pos)
    end
  end
end

decodeValue = function(str, pos)
  pos = skipWs(str, pos)
  local b = byte(str, pos)
  if not b then error("Unexpected end of JSON") end
  if b == 34 then
    return decodeString(str, pos)
  elseif b == 123 then
    return decodeObject(str, pos)
  elseif b == 91 then
    return decodeArray(str, pos)
  elseif b == 116 and sub(str, pos, pos + 3) == "true" then
    return true, pos + 4
  elseif b == 102 and sub(str, pos, pos + 4) == "false" then
    return false, pos + 5
  elseif b == 110 and sub(str, pos, pos + 3) == "null" then
    return nil, pos + 4
  elseif b == 45 or (b >= 48 and b <= 57) then
    return decodeNumber(str, pos)
  end
  error("Unexpected token at " .. pos .. ": " .. sub(str, pos, pos + 10))
end

function json.decode(str)
  if type(str) ~= "string" then error("json.decode expects string") end
  -- Strip UTF-8 BOM if present
  if sub(str, 1, 3) == "\239\187\191" then
    str = sub(str, 4)
  end
  local val, pos = decodeValue(str, 1)
  pos = skipWs(str, pos)
  if pos <= #str then
    error("Trailing characters in JSON at " .. pos)
  end
  return val
end

local encodeValue

local function encodeString(s)
  local escaped = s:gsub('[\\"%z\1-\31]', function(c)
    if c == '"' then return '\\"'
    elseif c == '\\' then return '\\\\'
    elseif c == '\b' then return '\\b'
    elseif c == '\f' then return '\\f'
    elseif c == '\n' then return '\\n'
    elseif c == '\r' then return '\\r'
    elseif c == '\t' then return '\\t'
    else return format('\\u%04x', byte(c))
    end
  end)
  return '"' .. escaped .. '"'
end

local function isArray(tbl)
  local n = #tbl
  local count = 0
  for k in pairs(tbl) do
    if type(k) ~= "number" or k < 1 or k > n or floor(k) ~= k then
      return false
    end
    count = count + 1
  end
  return count == n
end

encodeValue = function(v, indent, depth)
  local tv = type(v)
  if v == nil then
    return "null"
  elseif tv == "boolean" then
    return v and "true" or "false"
  elseif tv == "number" then
    if v ~= v or v == math.huge or v == -math.huge then return "null" end
    return format("%.14g", v)
  elseif tv == "string" then
    return encodeString(v)
  elseif tv == "table" then
    local pad = indent and ("\n" .. string.rep("  ", depth + 1)) or ""
    local endPad = indent and ("\n" .. string.rep("  ", depth)) or ""
    local sep = indent and ": " or ":"
    if isArray(v) then
      if #v == 0 then return "[]" end
      local parts = {}
      for i = 1, #v do
        parts[i] = encodeValue(v[i], indent, depth + 1)
      end
      return "[" .. pad .. concat(parts, "," .. pad) .. endPad .. "]"
    else
      local keys = {}
      for k in pairs(v) do
        if type(k) == "string" then keys[#keys + 1] = k end
      end
      if #keys == 0 then return "{}" end
      table.sort(keys)
      local parts = {}
      for i = 1, #keys do
        local k = keys[i]
        parts[i] = encodeString(k) .. sep .. encodeValue(v[k], indent, depth + 1)
      end
      return "{" .. pad .. concat(parts, "," .. pad) .. endPad .. "}"
    end
  end
  error("Unsupported type in json.encode: " .. tv)
end

function json.encode(v, pretty)
  return encodeValue(v, pretty == true, 0)
end

return json
