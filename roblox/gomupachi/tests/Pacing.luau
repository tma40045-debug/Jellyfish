--!nocheck
-- 進み具合のシミュレーション。ふつうに遊ぶ人が、各エリアに着くまで何分かかるかを数える。
-- 実行: luaurun tests/Pacing.luau （roblox/gomupachi で実行する）
-- 目安：エリア3まで約15分、エリア5まで約1時間、エリア10まで約15時間（企画書の「進む速さの目標」）。

ROOT = ROOT or "."
local load = compile(readfile(ROOT .. "/tests/loader.luau"), "loader")()
local Config = load("Config")
local Rules = load("Rules")

local MAX_HOURS = 40
local HIT_RATE = 0.85 -- 当たる割合
local JUST_RATE = 0.45 -- ジャストで離せる割合
local WEAK_RATE = 0.25 -- 弱点に当たる割合
local BOSS_MAX_SECONDS = 90 -- これより早く倒せそうなら、ボスに挑む

--[[
	決まった種から乱数を作る（毎回同じ結果になるように）。
	@param seed 種
	@return 0以上1未満の乱数を返す関数
]]
local function makeRng(seed)
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

--[[
	ダメージの増え方が、値段に対してどれだけ得かを比べて、ゴムと本体のどちらを買うか決める。
	@param d データ
	@return "rubber" / "frame" / nil
]]
local function bestUpgrade(d)
	local options = {}
	if d.rubber < Config.RubberMax then
		local gain = (1 + Config.RubberStep * (d.rubber + 1)) / (1 + Config.RubberStep * d.rubber)
		table.insert(options, { kind = "rubber", value = gain ^ (1 / Rules.rubberCost(d.rubber)), cost = Rules.rubberCost(d.rubber) })
	end
	local nextFrame = Config.Frames[d.frame + 1]
	if nextFrame then
		local gain = nextFrame.multiplier / Config.Frames[d.frame].multiplier
		table.insert(options, { kind = "frame", value = gain ^ (1 / nextFrame.cost), cost = nextFrame.cost })
	end
	table.sort(options, function(a, b)
		return a.value > b.value
	end)
	return options[1]
end

--[[
	1人ぶんを最後まで遊ばせて、各エリアに着いた時間（分）を返す。
	@param seed 乱数の種
	@return エリア番号 → 分
]]
local function simulate(seed)
	local rng = makeRng(seed)
	local d = Rules.newData()
	local reached = { [1] = 0 }
	local t = 0
	local hp = nil
	local fightingBoss = false
	local area = 1
	local cpsCarry = 0

	while t < MAX_HOURS * 3600 do
		-- 買い物：先に進むための弾を最優先、あとは得な方の強化
		local bought = true
		while bought do
			bought = false
			local nextAmmo = Config.Ammo[d.ammo + 1]
			if nextAmmo and d.ammo + 1 <= d.unlocked then
				if Rules.buyAmmo(d) then
					bought = true
				end
			else
				local option = bestUpgrade(d)
				if option and d.coins >= option.cost then
					if option.kind == "rubber" then
						Rules.buyRubber(d)
					else
						Rules.buyFrame(d)
					end
					bought = true
				end
			end
		end

		-- 壊しに行くエリア：弾が通る、いちばん奥のエリア
		local best = 1
		for i = 1, d.unlocked do
			if Rules.canDamage(d.ammo, i) then
				best = i
			end
		end
		if best ~= area then
			area = best
			hp = nil
			fightingBoss = false
		end

		local cycle = math.max(Config.Frames[d.frame].interval, Config.PullTime * 0.9 + 0.3)
		if hp == nil then
			local avg = Rules.shotDamage(d, area, 1, false) * HIT_RATE
			local bossSeconds = Rules.targetHp(area, true) / math.max(avg, 1e-9) * cycle
			fightingBoss = not d.bossBeaten[tostring(area)] and area == d.unlocked and area < #Config.Areas and bossSeconds <= BOSS_MAX_SECONDS
			hp = Rules.targetHp(area, fightingBoss)
		end

		-- 1発撃つ
		t += cycle
		cpsCarry += Rules.coinsPerSecond(d) * cycle
		d.coins += math.floor(cpsCarry)
		cpsCarry -= math.floor(cpsCarry)
		if rng() < HIT_RATE then
			local just = rng() < JUST_RATE
			local weak = rng() < WEAK_RATE
			local damage = Rules.shotDamage(d, area, if just then 0.9 else 1, weak)
			hp -= damage
			if hp <= 0 then
				d.coins += Rules.breakCoins(d, area, fightingBoss, just or weak)
				Rules.addFragments(d, area, if fightingBoss then Config.BossFragments else 1)
				local n = Rules.rollNakama(area, fightingBoss, just, weak, rng)
				if n then
					Rules.addNakama(d, n)
				end
				if fightingBoss and Rules.beatBoss(d, area) then
					reached[d.unlocked] = t / 60
				end
				hp = nil
			end
		end
		if d.unlocked == #Config.Areas and reached[#Config.Areas] then
			break
		end
	end
	return reached
end

local seeds = { 1, 7, 42, 99, 2026 }
local results = {}
for _, seed in seeds do
	table.insert(results, simulate(seed))
end
print("エリア  到着までの時間（5人の平均。分）")
for i = 1, #Config.Areas do
	local total, count = 0, 0
	for _, r in results do
		if r[i] then
			total += r[i]
			count += 1
		end
	end
	if count > 0 then
		local minutes = total / count
		local text = if minutes >= 60 then string.format("%dh%02dm", math.floor(minutes / 60), math.floor(minutes % 60)) else string.format("%.1f分", minutes)
		print(string.format("  %2d   %s（%d人が到着）", i, text, count))
	else
		print(string.format("  %2d   %d時間以内に誰も届かない", i, MAX_HOURS))
	end
end
