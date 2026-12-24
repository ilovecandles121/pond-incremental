--!nocheck
-- Visible pond upgrades. Each pond tier changes the water colour and dresses the shore:
-- 1 muddy puddle, 2 pebbles, 3 stone rim and flower beds, 4 carved rim and a wooden dock,
-- 5 glowing lanterns, 6 moonlit stone, floating petals and a pale glow.
-- Redrawn whenever the tier or the shape of the pond changes. Purely cosmetic.
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Geo = require(RS.Shared.Geo)
local Canvas = require(script.Parent.Canvas)
local H = Canvas.hex
local rgba = Canvas.rgba
local TAU = math.pi * 2

local T = {}
local ctx, level = nil, 0
local decor, glow, decorImg, glowImg

local WATER = {
  Color3.fromRGB(176, 204, 160), Color3.fromRGB(214, 238, 228), Color3.fromRGB(228, 246, 240),
  Color3.fromRGB(196, 238, 236), Color3.fromRGB(206, 226, 255), Color3.fromRGB(190, 206, 255),
}

local function hash(a, b) return (math.sin(a * 12.9898 + b * 78.233) * 43758.5453) % 1 end

local function destroyOld()
  if decor then decor:Destroy(); decor = nil end
  if glow then glow:Destroy(); glow = nil end
  if decorImg then decorImg:Destroy(); decorImg = nil end
  if glowImg then glowImg:Destroy(); glowImg = nil end
end

local function build()
  destroyOld()
  if not ctx or level < 1 then return end
  local discs = ctx.discs
  if #discs == 0 then return end
  local x0, y0, x1, y1 = Geo.extents(discs)
  local M = 34
  local ox, oy = math.floor(x0) - M, math.floor(y0) - M
  local w, h = math.ceil(x1 - x0) + 2 * M, math.ceil(y1 - y0) + 2 * M
  local c, g = Canvas.new(w, h), Canvas.new(w, h)
  local function px(x, y, col) c:set(math.floor(x) - ox, math.floor(y) - oy, col) end
  local function field(x, y) return Geo.field(discs, x, y) end

  local MUD1, MUD2 = H("#5b4430"), H("#74583c")
  local PEB_A, PEB_B = H("#8c8c86"), H("#b4b4aa")
  local INNER = if level >= 6 then H("#3d4a6a") else H("#4a4a46")
  local MIDA = if level >= 6 then H("#8fa3c2") elseif level >= 4 then H("#9a8f7a") else H("#8c8c86")
  local MIDB = if level >= 6 then H("#a8bbd8") elseif level >= 4 then H("#b3a88e") else H("#a3a39b")
  local CAP = if level >= 6 then H("#d6e8fa") elseif level >= 4 then H("#e4dcc4") else H("#bdbdb2")
  local MOSS = H("#5fa84a")
  local FLOWERS = { H("#e8697a"), H("#ffd24a"), H("#f4efe3"), H("#c58cf0") }
  local LEAF = H("#3f9440")
  local LAMP = if level >= 6 then H("#aee4ff") else H("#ffd66b")
  local LAMPHI = if level >= 6 then H("#ffffff") else H("#fff2b0")
  local GR, GG, GB = if level >= 6 then 150 else 255, if level >= 6 then 215 else 200, if level >= 6 then 255 else 90

  local function glowAt(cx, cy, r, maxA)
    local gx, gy = math.floor(cx) - ox, math.floor(cy) - oy
    for dy = -r, r do
      for dx = -r, r do
        local d = math.sqrt(dx * dx + dy * dy)
        if d < r then
          local a = (1 - d / r) ^ 2 * maxA
          g:over(gx + dx, gy + dy, rgba(GR, GG, GB, math.floor(a)))
        end
      end
    end
  end

  local dock, lanterns = nil, {}
  for _, d in ipairs(discs) do
    local step = 1.1 / d.r
    local a, acc, accL, seg = 0, 0, 20, 0
    while a < TAU do
      local nx, ny = math.cos(a), math.sin(a)
      local ex, ey = d.x + nx * d.r, d.y + ny * d.r
      if math.abs(field(ex, ey)) < 1.2 then
        acc += 1.1; accL += 1.1
        seg = math.floor(acc / 3)
        if level == 1 then
          for t = -1, 1 do px(ex + nx * t, ey + ny * t, if hash(ex + t, ey) < 0.5 then MUD1 else MUD2) end
        end
        if level == 2 and acc >= 9 then
          acc = 0
          local bx, by = ex + nx * 2.5, ey + ny * 2.5
          local pc = if hash(bx, by) < 0.5 then PEB_A else PEB_B
          px(bx, by, pc); px(bx + 1, by, pc); px(bx, by + 1, PEB_A); px(bx + 1, by + 1, PEB_A)
          px(bx, by - 1, PEB_B)
        end
        if level >= 3 then
          for t = 1, 3 do
            local col = if t == 1 then INNER elseif t == 3 then CAP else (if seg % 2 == 0 then MIDA else MIDB)
            if t == 3 and hash(ex, ey) < 0.07 then col = MOSS end
            px(ex + nx * t, ey + ny * t, col)
          end
          if hash(ex * 3.1, ey * 2.3) < 0.2 then
            local fd = 5 + math.floor(hash(ey, ex) * 2)
            px(ex + nx * fd, ey + ny * fd, FLOWERS[1 + math.floor(hash(ex, ey * 1.7) * #FLOWERS)])
            px(ex + nx * (fd + 1), ey + ny * (fd + 1), LEAF)
          end
        end
        if level >= 4 and ny > 0.55 and (not dock or ey > dock.y) then dock = { x = ex, y = ey, nx = nx, ny = ny } end
        if level >= 5 and accL >= 38 then
          accL = 0
          table.insert(lanterns, { x = ex + nx * 8, y = ey + ny * 8 })
        end
      end
      a += step
    end
  end

  if dock then
    local px_, py_ = -dock.ny, dock.nx
    for s = -3, 16 do
      for wd = -3, 3 do
        local x, y = dock.x + dock.nx * s + px_ * wd, dock.y + dock.ny * s + py_ * wd
        local col = if (s % 3 == 0) then H("#7a4e28") else H("#a87444")
        if math.abs(wd) == 3 then col = H("#7a4e28") end
        px(x, y, col)
      end
    end
    for _, e in { -3, 3 } do
      for k = 0, 1 do px(dock.x + dock.nx * 16 + px_ * e, dock.y + dock.ny * 16 + py_ * e - k, H("#3a2a20")) end
    end
  end

  for _, l in lanterns do
    if not dock or (l.x - dock.x) ^ 2 + (l.y - dock.y) ^ 2 > 18 * 18 then
      for k = 0, 5 do px(l.x, l.y - k, H("#3a2a20")) end
      for dx = -1, 1 do for dy = -4, -2 do px(l.x + dx, l.y - 4 + (dy + 4) - 2, LAMP) end end
      px(l.x, l.y - 6, LAMPHI)
      glowAt(l.x, l.y - 5, 14, 90)
    end
  end

  if level >= 6 then
    for i = 1, 90 do
      local x = x0 + hash(i, 7.7) * (x1 - x0)
      local y = y0 + hash(3.3, i) * (y1 - y0)
      if field(x, y) > 8 and hash(i, 1.9) < 0.35 then
        local pc = if hash(i, 5.5) < 0.5 then H("#ffffff") else H("#ffd6f0")
        px(x, y, pc); px(x - 1, y, H("#cfe3f5")); px(x + 1, y, H("#cfe3f5")); px(x, y - 1, H("#cfe3f5"))
        glowAt(x, y, 5, 70)
      end
    end
  end

  decorImg = c:toImage()
  decor = Instance.new("ImageLabel")
  decor.BackgroundTransparency = 1; decor.BorderSizePixel = 0; decor.Active = false
  decor.ResampleMode = Enum.ResamplerMode.Pixelated
  decor.ImageContent = Content.fromObject(decorImg)
  decor.Position = UDim2.fromOffset(ox, oy); decor.Size = UDim2.fromOffset(w, h)
  decor.ZIndex = 5; decor.Name = "PondDecor"; decor.Parent = ctx.cam

  if level >= 5 then
    glowImg = g:toImage()
    glow = Instance.new("ImageLabel")
    glow.BackgroundTransparency = 1; glow.BorderSizePixel = 0; glow.Active = false
    glow.ResampleMode = Enum.ResamplerMode.Pixelated
    glow.ImageContent = Content.fromObject(glowImg)
    glow.Position = UDim2.fromOffset(ox, oy); glow.Size = UDim2.fromOffset(w, h)
    glow.ZIndex = 3050; glow.Name = "PondGlow"; glow.ImageTransparency = 0.1; glow.Parent = ctx.cam
    TweenService:Create(glow, TweenInfo.new(1.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { ImageTransparency = 0.45 }):Play()
  end
end

function T.set(lvl, animate, context)
  ctx = context
  local changed = lvl ~= level
  level = math.clamp(lvl, 1, #WATER)
  local tint = WATER[level]
  for _, wl in { ctx.w1, ctx.w2 } do
    if animate and changed then TweenService:Create(wl, TweenInfo.new(1.4), { ImageColor3 = tint }):Play()
    else wl.ImageColor3 = tint end
  end
  build()
  if animate and changed and decor then
    decor.ImageTransparency = 1
    TweenService:Create(decor, TweenInfo.new(1.0), { ImageTransparency = 0 }):Play()
  end
end

function T.refresh() if ctx then build() end end

return T
