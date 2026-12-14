--!nocheck
-- 進み方のシミュレーション。「ふつうのプレイヤー」を機械的に遊ばせて、
-- 各エリアに初めて届くまでの時間を測る。企画書の目標（エリア3まで10分、エリア6まで2時間）と比べて数値を調整する。
-- 実行: luaurun tests/Pacing.luau （roblox/soda-rocket で実行する）

ROOT = ROOT or "."
local load = compile(readfile(ROOT .. "/tests/loader.luau"), "loader")()
local Config = load("Config")
local Rules = load("Rules")

local CYCLE_SECONDS = Config.FillTime + Config.FlightTime + 1 -- 振る2秒 + 飛行5秒 + 結果を見る1秒
local MAX_HOURS = 40

--[[
	決まった順の乱数を作る（毎回同じ結果になるように）。
	@param seed 種
	@return 乱数
]]
local function makeRng(seed)
	local state = seed
	return {
		NextNumber = function()
			state = (state * 1103515245 + 12345) % 2147483648
			return state / 2147483648
		end,
	}
end

--[[
	1人のプレイヤーをシミュレーションする。
	@param seed 乱数の種
	@return エリアごとの初到達時刻（秒）
]]
local function simulate(seed)
	local rng = makeRng(seed)
	local data = Rules.newData()
	local reached = { [1] = 0 }
	local time = 0
	while time < MAX_HOURS * 3600 and not reached[#Config.Layers] do
		-- 黄色ゾーン（0.96）を狙う。うまい人ほど成功するが、ここでは6割が狙いどおり、残りは早めに離す
		local aim = if rng:NextNumber() < 0.6 then 0.96 else 0.85
		local bustAt = Rules.rollBustAt(rng)
		local busted = bustAt <= aim
		local p = if busted then bustAt else aim
		local base = Rules.launchHeight(data, p, busted)
		-- 泡は8割タップできる
		local boosts = 0
		for _ = 1, data.boostLevel do
			if rng:NextNumber() < 0.8 then
				boosts += 1
			end
		end
		local height = Rules.finalHeight(base, boosts, 0)
		local layer = Rules.layerFor(height)
		local luck = Rules.luck(data, layer, 0)
		Rules.addPet(data, { layer = layer, rarity = Rules.rollRarity(luck, rng), mutation = Rules.rollMutation(1, rng) })
		Rules.recordHeight(data, height)
		for i = 1, layer do
			reached[i] = reached[i] or time
		end

		time += CYCLE_SECONDS
		data.coins += Rules.coinsPerSecond(data) * CYCLE_SECONDS

		-- 買える中で一番安い強化を、買えなくなるまで買う
		while true do
			local bestKind, bestCost = nil, math.huge
			for _, kind in { "power", "bottle", "flavor", "boost", "slot" } do
				local cost = Rules.upgradeCost(data, kind)
				if cost and cost < bestCost then
					bestKind, bestCost = kind, cost
				end
			end
			if not bestKind or data.coins < bestCost then
				break
			end
			Rules.buyUpgrade(data, bestKind)
		end

		-- 転生できるようになったらすぐ転生し、王冠で一番安い強化を買う
		if Rules.canRebirth(data) then
			Rules.rebirth(data)
			rebirthTimes = rebirthTimes or {}
			table.insert(rebirthTimes, time)
			while true do
				local bestId, bestCost = nil, math.huge
				for _, upgrade in Config.CrownUpgrades do
					local cost = Rules.crownUpgradeCost(data, upgrade.id)
					if cost and cost < bestCost then
						bestId, bestCost = upgrade.id, cost
					end
				end
				if not bestId or data.crowns < bestCost then
					break
				end
				Rules.buyCrownUpgrade(data, bestId)
			end
		end
	end
	return reached, data
end

--[[
	秒を「1時間23分」のような文字にする。
	@param seconds 秒
	@return 文字列
]]
local function clock(seconds)
	if not seconds then
		return "届かず"
	end
	local h = math.floor(seconds / 3600)
	local m = math.floor(seconds % 3600 / 60)
	return if h > 0 then string.format("%d時間%02d分", h, m) else string.format("%d分", m)
end

local runs = 5
local sums = {}
for seed = 1, runs do
	local reached, data = simulate(seed * 7919)
	local parts = {}
	for i = 2, #Config.Layers do
		table.insert(parts, string.format("%s:%s", Config.Layers[i].name, clock(reached[i])))
		sums[i] = (sums[i] or 0) + (reached[i] or MAX_HOURS * 3600)
	end
	print(string.format("seed %d  転生%d回  %s", seed, data.rebirths, table.concat(parts, "  ")))
	if rebirthTimes then
		local list = {}
		for i, t in rebirthTimes do
			if i <= 6 then
				table.insert(list, clock(t))
			end
		end
		print("        転生した時刻: " .. table.concat(list, ", "))
	end
	rebirthTimes = nil
end
print("平均:")
for i = 2, #Config.Layers do
	print(string.format("  %s（%s m）: %s", Config.Layers[i].name, tostring(Config.Layers[i].height), clock(sums[i] / runs)))
end
