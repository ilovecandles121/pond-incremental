--!nocheck
local Util = {}

local SUFFIX = { "", "K", "M", "B", "T", "Qa", "Qi" }
function Util.fmt(n)
	n = math.floor(n + 1e-6)
	if n < 1000 then return tostring(n) end
	local i = 1
	local v = n
	while v >= 1000 and i < #SUFFIX do v /= 1000; i += 1 end
	if v < 10 then return string.format("%.2f%s", v, SUFFIX[i]) end
	if v < 100 then return string.format("%.1f%s", v, SUFFIX[i]) end
	return string.format("%d%s", v, SUFFIX[i])
end

function Util.rate(n)
	if n < 10 then return string.format("%.1f", n) end
	return Util.fmt(n)
end

-- wood-and-cream palette shared by every panel
Util.C = {
	ink = Color3.fromRGB(43, 26, 18), wood = Color3.fromRGB(111, 74, 46), woodL = Color3.fromRGB(150, 104, 66), woodD = Color3.fromRGB(77, 48, 32),
	cream = Color3.fromRGB(245, 230, 184), creamD = Color3.fromRGB(222, 200, 148), gold = Color3.fromRGB(242, 184, 75),
	leaf = Color3.fromRGB(92, 174, 79), leafD = Color3.fromRGB(58, 120, 58), red = Color3.fromRGB(201, 71, 58), blue = Color3.fromRGB(79, 134, 198),
	grey = Color3.fromRGB(150, 140, 120),
}

Util.FONT = Enum.Font.Arcade

return Util
