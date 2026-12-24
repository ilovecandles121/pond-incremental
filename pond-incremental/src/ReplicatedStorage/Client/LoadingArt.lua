--!nocheck
-- Pixel art for the loading screen, all drawn in code: a dim meadow with ponds, the POND logo and a lotus.
local RS = game:GetService("ReplicatedStorage")
local Geo = require(RS.Shared.Geo)
local Canvas = require(script.Parent.Canvas)
local rgba = Canvas.rgba

local M = {}

local function pack(c) return { img = c:toImage(), w = c.w, h = c.h } end

function M.scene(w, h)
  local c = Canvas.new(w, h)
  local G = { rgba(18, 50, 38), rgba(24, 64, 44), rgba(32, 80, 52), rgba(13, 40, 32) }
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local n = Geo.noise(x / 9 + 4, y / 9 + 7) * 0.7 + Geo.noise(x / 2.3, y / 2.3) * 0.3
      c:set(x, y, if n > 0.64 then G[3] elseif n > 0.46 then G[2] elseif n > 0.3 then G[1] else G[4])
    end
  end
  -- winding dirt path
  for i = 0, 1000 do
    local t = i / 1000
    local x = t * w
    local y = h * 0.6 + math.sin(t * 6) * h * 0.07 + math.sin(t * 15) * 1.5
    for dy = -1, 1 do c:set(math.floor(x), math.floor(y) + dy, if dy == 0 then rgba(78, 60, 38) else rgba(60, 48, 32)) end
  end
  -- ponds
  local ponds = {
    { w * 0.2, h * 0.74, 19, 11 }, { w * 0.82, h * 0.27, 24, 14 }, { w * 0.8, h * 0.84, 13, 8 }, { w * 0.3, h * 0.2, 11, 7 }, { w * 0.55, h * 0.9, 9, 5 },
  }
  local function pondD(p, x, y, k)
    local dx, dy = (x - p[1]) / p[3], (y - p[2]) / p[4]
    return dx * dx + dy * dy + (Geo.noise(x / 4 + k * 11, y / 4) - 0.5) * 0.4
  end
  for k, p in ipairs(ponds) do
    for y = math.floor(p[2] - p[4] - 4), math.ceil(p[2] + p[4] + 4) do
      for x = math.floor(p[1] - p[3] - 4), math.ceil(p[1] + p[3] + 4) do
        local d = pondD(p, x, y, k)
        if d < 1.0 then
          local col = rgba(22, 62, 98)
          if d < 0.45 then col = rgba(16, 48, 82) end
          if (x + y * 2) % 5 == 0 and Geo.noise(x / 3, y / 3) > 0.55 then col = rgba(40, 96, 140) end
          if d > 0.82 then col = rgba(52, 110, 150) end
          c:set(x, y, col)
        elseif d < 1.28 then
          c:set(x, y, if (x + y) % 2 == 0 then rgba(104, 84, 54) else rgba(84, 68, 44))
        end
      end
    end
    -- lily pads
    local r = Random.new(k * 17)
    for i = 1, 3 + k % 3 do
      local px = p[1] + r:NextNumber(-0.55, 0.55) * p[3]
      local py = p[2] + r:NextNumber(-0.5, 0.5) * p[4]
      c:disc(math.floor(px), math.floor(py), 2, rgba(44, 128, 64))
      c:set(math.floor(px) + 2, math.floor(py), rgba(16, 48, 82))
      if i % 2 == 0 then c:set(math.floor(px), math.floor(py), rgba(240, 130, 160)) end
    end
  end
  local function inPond(x, y)
    for k, p in ipairs(ponds) do if pondD(p, x, y, k) < 1.5 then return true end end
    return false
  end
  -- trees and bushes
  local r = Random.new(5)
  for i = 1, 90 do
    local x, y = r:NextInteger(0, w - 1), r:NextInteger(0, h - 1)
    if not inPond(x, y) then
      local rad = r:NextInteger(3, 5)
      c:disc(x + 1, y + 1, rad, rgba(8, 28, 24))
      c:disc(x, y, rad, rgba(11, 38, 30))
      c:disc(x - 1, y - 1, math.max(1, rad - 2), rgba(24, 74, 46))
      c:set(x - 2, y - 2, rgba(40, 104, 60))
    end
  end
  -- tiny flowers
  for i = 1, 70 do
    local x, y = r:NextInteger(0, w - 1), r:NextInteger(0, h - 1)
    if not inPond(x, y) then c:set(x, y, if i % 3 == 0 then rgba(236, 210, 120) elseif i % 3 == 1 then rgba(220, 150, 170) else rgba(190, 210, 230)) end
  end
  return pack(c)
end

local FONT = {
  I = { "#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####" },
  C = { ".####", "#....", "#....", "#....", "#....", "#....", ".####" },
  R = { "####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#" },
  E = { "#####", "#....", "#....", "####.", "#....", "#....", "#####" },
  M = { "#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#" },
  T = { "#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.." },
  A = { ".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#" },
  L = { "#....", "#....", "#....", "#....", "#....", "#....", "#####" },
  P = { "####.", "#...#", "#...#", "####.", "#....", "#....", "#...." },
  O = { ".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###." },
  N = { "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#" },
  D = { "####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####." },
}

-- chunky bevelled lettering: lit top edge, dark bottom edge, ink outline, wooden drop shadow
function M.logo(text, theme)
  local S, pad = (theme and theme.S) or 3, 5
  local gold = theme and theme.gold
  local n = #text
  local cols = n * 5 + (n - 1)
  local w, h = cols * S + pad * 2, 7 * S + pad * 2
  local mask = {}
  local function m(x, y) return mask[y * w + x] == true end
  for i = 1, n do
    local rows = FONT[text:sub(i, i)]
    for ry = 1, 7 do
      for rx = 1, 5 do
        if rows[ry]:sub(rx, rx) == "#" then
          for dy = 0, S - 1 do
            for dx = 0, S - 1 do
              mask[(pad + (ry - 1) * S + dy) * w + pad + ((i - 1) * 6 + rx - 1) * S + dx] = true
            end
          end
        end
      end
    end
  end
  local c = Canvas.new(w, h)
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if m(x, y) and not m(x + 2, y + 3) then c:set(x + 2, y + 3, rgba(6, 14, 10, 230)) end
    end
  end
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if not m(x, y) then
        local near = false
        for dy = -1, 1 do for dx = -1, 1 do if m(x + dx, y + dy) then near = true end end end
        if near then c:set(x, y, if gold then rgba(46, 28, 14) else rgba(22, 34, 24)) end
      end
    end
  end
  local TOP = if gold then rgba(255, 246, 196) else rgba(222, 255, 160)
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if m(x, y) then
        local col
        if not m(x, y - 1) then col = TOP
        elseif not m(x, y - 2) then col = if gold then rgba(255, 220, 120) else rgba(160, 238, 108)
        elseif not m(x, y + 1) then col = if gold then rgba(140, 86, 30) else rgba(36, 102, 52)
        elseif not m(x, y + 2) then col = if gold then rgba(190, 122, 38) else rgba(52, 138, 62)
        else
          local k = (y - pad) / (7 * S)
          col = if gold then Canvas.mix(rgba(255, 204, 84), rgba(232, 160, 52), math.clamp(k, 0, 1)) else Canvas.mix(rgba(126, 218, 88), rgba(70, 172, 72), math.clamp(k, 0, 1))
        end
        if not m(x - 1, y) and col ~= TOP then col = Canvas.mix(col, rgba(220, 255, 170), 0.35) end
        c:set(x, y, col)
      end
    end
  end
  for _, p in { { pad + 2, pad + 1 }, { pad + 14 * S, pad + 1 }, { w - pad - 3, pad + 5 } } do
    c:set(p[1], p[2], rgba(255, 255, 235))
  end
  return pack(c)
end

-- a pink lotus on a lily pad
function M.lotus()
  local c = Canvas.new(26, 18)
  c:ellipse(13, 13, 11, 4, rgba(52, 150, 68))
  c:ellipse(13, 13, 8, 2, rgba(84, 190, 88))
  c:set(21, 13, 0); c:set(22, 13, 0); c:set(22, 14, 0)
  c:ellipse(8, 9, 2, 4, rgba(236, 130, 168))
  c:ellipse(18, 9, 2, 4, rgba(236, 130, 168))
  c:ellipse(13, 7, 3, 6, rgba(255, 176, 200))
  c:ellipse(13, 10, 5, 3, rgba(255, 206, 222))
  c:set(13, 3, rgba(255, 244, 248)); c:set(13, 4, rgba(255, 244, 248))
  c:set(13, 9, rgba(255, 214, 90)); c:set(12, 9, rgba(255, 214, 90)); c:set(14, 9, rgba(255, 214, 90))
  c:outline(rgba(34, 26, 32))
  return pack(c)
end

-- a little frog that sits on the ribbon and blinks (open = false gives the closed-eyes frame)
function M.frog(open)
  local c = Canvas.new(20, 15)
  c:ellipse(4, 12, 3, 1, rgba(52, 140, 62)); c:ellipse(15, 12, 3, 1, rgba(52, 140, 62))
  c:ellipse(10, 9, 8, 4, rgba(74, 176, 74))
  c:ellipse(10, 10, 5, 2, rgba(176, 232, 128))
  c:disc(5, 4, 2, rgba(74, 176, 74)); c:disc(14, 4, 2, rgba(74, 176, 74))
  if open then
    c:set(5, 4, rgba(250, 250, 240)); c:set(14, 4, rgba(250, 250, 240))
    c:set(6, 4, rgba(20, 24, 20)); c:set(15, 4, rgba(20, 24, 20))
  else
    c:set(4, 4, rgba(20, 24, 20)); c:set(5, 4, rgba(20, 24, 20)); c:set(6, 4, rgba(20, 24, 20))
    c:set(13, 4, rgba(20, 24, 20)); c:set(14, 4, rgba(20, 24, 20)); c:set(15, 4, rgba(20, 24, 20))
  end
  for x = 7, 12 do c:set(x, 8, rgba(36, 90, 44)) end
  c:set(9, 7, rgba(52, 140, 62)); c:set(11, 7, rgba(52, 140, 62))
  c:outline(rgba(22, 34, 24))
  return pack(c)
end

return M
