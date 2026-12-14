--!strict
-- 大きな数字を、子どもにも読みやすい「万・億・兆」の形にする表示用モジュール。

local Format = {}

local UNITS = {
	{ value = 1e16, label = "京" },
	{ value = 1e12, label = "兆" },
	{ value = 1e8, label = "億" },
	{ value = 1e4, label = "万" },
}

--[[
	数字を「1.2万」「35億」のように短くする。1万未満はカンマ区切りの整数にする。
	@param n 数字
	@return 表示用の文字列
]]
function Format.number(n: number): string
	if n ~= n then
		return "0"
	end
	local sign = if n < 0 then "-" else ""
	n = math.abs(n)
	for _, unit in UNITS do
		if n >= unit.value then
			local scaled = n / unit.value
			local text = if scaled >= 100 then string.format("%d", math.floor(scaled)) else string.format("%.1f", math.floor(scaled * 10) / 10)
			text = string.gsub(text, "%.0$", "")
			return sign .. text .. unit.label
		end
	end
	local whole = tostring(math.floor(n))
	local withCommas = string.reverse((string.gsub(string.reverse(whole), "(%d%d%d)", "%1,")))
	withCommas = string.gsub(withCommas, "^,", "")
	return sign .. withCommas
end

--[[
	高さを「123 m」「4.5万 m」のように表示する。
	@param meters 高さ（m）
	@return 表示用の文字列
]]
function Format.height(meters: number): string
	return Format.number(meters) .. " m"
end

return Format
