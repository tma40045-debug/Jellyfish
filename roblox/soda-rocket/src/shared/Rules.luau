--!strict
-- ゲームのルール（計算と抽選）だけを集めたモジュール。
-- Roblox のサービスに触らない純粋な関数だけにしているので、サーバーでもテストでも同じように動く。

local Config = require(script.Parent.Config)

local Rules = {}

-- 乱数の出どころ。Random.new() をそのまま渡せるし、テストでは決まった値を返す偽物を渡せる。
export type Rng = { NextNumber: (self: any) -> number }

-- 1匹のアワっこ。layer = 生まれたエリア、rarity = レア度、mutation = 変異（0 は変異なし）。
export type Pet = { layer: number, rarity: number, mutation: number }

-- 保存するプレイヤーデータ。
export type Data = {
	coins: number,
	powerLevel: number,
	bottle: number,
	flavor: number,
	boostLevel: number,
	slots: number,
	bestHeight: number,
	launches: number,
	pets: { Pet },
	lastSeen: number,
}

--[[
	新しく始めるプレイヤーのデータを作る。
	@return 初期値のデータ
]]
function Rules.newData(): Data
	return {
		coins = Config.StartCoins,
		powerLevel = 0,
		bottle = 1,
		flavor = 1,
		boostLevel = 1,
		slots = Config.StartSlots,
		bestHeight = 0,
		launches = 0,
		pets = {},
		lastSeen = 0,
	}
end

--[[
	古いセーブや壊れたセーブを、今のデータの形にそろえる。
	無い項目は初期値で埋め、範囲外の値は範囲内に戻す。
	@param saved DataStore から読んだ値（nil や想定外の型もありうる）
	@return そろえたデータ
]]
function Rules.normalize(saved: any): Data
	local data = Rules.newData()
	if type(saved) ~= "table" then
		return data
	end
	local function num(value: any, fallback: number, min: number, max: number): number
		if type(value) ~= "number" or value ~= value then
			return fallback
		end
		return math.clamp(value, min, max)
	end
	data.coins = num(saved.coins, data.coins, 0, math.huge)
	data.powerLevel = math.floor(num(saved.powerLevel, 0, 0, Config.MaxPowerLevel))
	data.bottle = math.floor(num(saved.bottle, 1, 1, #Config.Bottles))
	data.flavor = math.floor(num(saved.flavor, 1, 1, #Config.Flavors))
	data.boostLevel = math.floor(num(saved.boostLevel, 1, 1, Config.MaxBoostLevel))
	data.slots = math.floor(num(saved.slots, Config.StartSlots, Config.StartSlots, Config.MaxSlots))
	data.bestHeight = num(saved.bestHeight, 0, 0, math.huge)
	data.launches = math.floor(num(saved.launches, 0, 0, math.huge))
	data.lastSeen = num(saved.lastSeen, 0, 0, math.huge)
	if type(saved.pets) == "table" then
		for _, pet in saved.pets do
			if type(pet) == "table" then
				local layer = math.floor(num(pet.layer, 1, 1, #Config.Layers))
				local rarity = math.floor(num(pet.rarity, 1, 1, #Config.Rarities))
				local mutation = math.floor(num(pet.mutation, 0, 0, #Config.Mutations))
				table.insert(data.pets, { layer = layer, rarity = rarity, mutation = mutation })
			end
		end
	end
	return data
end

--[[
	ゲージが p のときに、次の Tick で暴発する確率。
	@param p ゲージ量（0〜1）
	@return 確率（0〜1）
]]
function Rules.bustChance(p: number): number
	if p <= Config.DangerStart then
		return 0
	end
	return math.min((p - Config.DangerStart) * Config.BustRate, 1)
end

--[[
	振り始めた時点で「どのゲージ量で暴発するか」を先に決める。
	サーバーが先に決めておくことで、クライアントは暴発のタイミングを知ることができない。
	@param rng 乱数
	@return 暴発するゲージ量（0.85より大きく1以下。1なら満タンで必ず暴発）
]]
function Rules.rollBustAt(rng: Rng): number
	local step = Config.Tick / Config.FillTime
	local p = Config.DangerStart
	while p < 1 do
		p += step
		if rng:NextNumber() < Rules.bustChance(p) then
			return math.min(p, 1)
		end
	end
	return 1
end

--[[
	ゲージ量が高さに与える倍率 S(p)。
	@param p ゲージ量（0〜1）
	@param busted 暴発したかどうか
	@return 倍率
]]
function Rules.shakeFactor(p: number, busted: boolean): number
	local s = math.clamp(p, 0, 1) ^ 1.5
	if busted then
		return s * Config.BustPenalty
	end
	if p >= Config.PerfectMin and p <= Config.PerfectMax then
		return s * Config.PerfectBonus
	end
	return s
end

--[[
	「シュワ最高！」になるゲージ量かどうか。
	@param p ゲージ量
	@param busted 暴発したかどうか
	@return 最高なら true
]]
function Rules.isPerfect(p: number, busted: boolean): boolean
	return not busted and p >= Config.PerfectMin and p <= Config.PerfectMax
end

--[[
	発射した瞬間の高さ（追いシュワとカンパイの前）。
	@param data プレイヤーデータ
	@param p ゲージ量
	@param busted 暴発したかどうか
	@return 高さ（m）
]]
function Rules.launchHeight(data: Data, p: number, busted: boolean): number
	return Config.power(data.powerLevel) * Rules.shakeFactor(p, busted) * Config.Bottles[data.bottle].mult
end

--[[
	カンパイコンボの倍率。
	@param others 自分以外に、前後の時間内に打った人数
	@return 倍率（1〜1.6）
]]
function Rules.kanpaiMultiplier(others: number): number
	return 1 + Config.KanpaiBonus * math.min(others, Config.KanpaiMaxPeople)
end

--[[
	着地したときの最終的な高さ。
	@param base 発射した瞬間の高さ
	@param boosts 追いシュワが成功した回数
	@param others カンパイの相手の人数
	@return 高さ（m）
]]
function Rules.finalHeight(base: number, boosts: number, others: number): number
	return base * (1 + Config.BoostBonus * boosts) * Rules.kanpaiMultiplier(others)
end

--[[
	高さから、到達したエリアの番号を決める。
	@param height 高さ（m）
	@return エリア番号（1から）
]]
function Rules.layerFor(height: number): number
	local index = 1
	for i, layer in Config.Layers do
		if height >= layer.height then
			index = i
		end
	end
	return index
end

--[[
	運を反映した、各レア度の出る確率を計算する。重み = 基本の重み × 運^k。
	@param luck 運の倍率
	@return レア度ごとの確率（合計1）
]]
function Rules.rarityOdds(luck: number): { number }
	local weights = {}
	local total = 0
	for i, rarity in Config.Rarities do
		weights[i] = rarity.weight * luck ^ rarity.k
		total += weights[i]
	end
	for i, w in weights do
		weights[i] = w / total
	end
	return weights
end

--[[
	運を反映してレア度を抽選する。
	@param luck 運の倍率
	@param rng 乱数
	@return レア度の番号（1から）
]]
function Rules.rollRarity(luck: number, rng: Rng): number
	local pick = rng:NextNumber()
	local odds = Rules.rarityOdds(luck)
	for i, chance in odds do
		pick -= chance
		if pick < 0 then
			return i
		end
	end
	return #odds
end

--[[
	変異を抽選する。レアな変異から順に判定する。
	@param mult 確率の倍率（フィズタイム中は2）
	@param rng 乱数
	@return 変異の番号（0 は変異なし）
]]
function Rules.rollMutation(mult: number, rng: Rng): number
	for i, mutation in Config.Mutations do
		if rng:NextNumber() < mutation.chance * mult then
			return i
		end
	end
	return 0
end

--[[
	アワっこ1匹の毎秒コイン。
	@param pet アワっこ
	@return 毎秒コイン
]]
function Rules.petCps(pet: Pet): number
	local mult = if pet.mutation > 0 then Config.Mutations[pet.mutation].mult else 1
	return Config.Rarities[pet.rarity].cps * Config.Layers[pet.layer].income * mult
end

--[[
	アワっこの表示名（変異があれば頭に付ける）。
	@param pet アワっこ
	@return 表示名
]]
function Rules.petName(pet: Pet): string
	local name = Config.PetNames[pet.layer][pet.rarity]
	if pet.mutation > 0 then
		return Config.Mutations[pet.mutation].name .. " " .. name
	end
	return name
end

--[[
	毎秒コインが多い順に並べたアワっこの番号の一覧。
	冷蔵庫には、この先頭から枠の数だけが自動で入る。
	@param data プレイヤーデータ
	@return data.pets の番号の配列（強い順）
]]
function Rules.sortedPetIndexes(data: Data): { number }
	local indexes = {}
	for i in data.pets do
		table.insert(indexes, i)
	end
	table.sort(indexes, function(a, b)
		local ca, cb = Rules.petCps(data.pets[a]), Rules.petCps(data.pets[b])
		if ca == cb then
			return a < b
		end
		return ca > cb
	end)
	return indexes
end

--[[
	冷蔵庫に入っているアワっこ（強い順に枠の数まで）。
	@param data プレイヤーデータ
	@return アワっこの配列
]]
function Rules.fridge(data: Data): { Pet }
	local result = {}
	for _, index in Rules.sortedPetIndexes(data) do
		if #result >= data.slots then
			break
		end
		table.insert(result, data.pets[index])
	end
	return result
end

--[[
	冷蔵庫のアワっこから入る毎秒コインの合計。
	@param data プレイヤーデータ
	@return 毎秒コイン
]]
function Rules.coinsPerSecond(data: Data): number
	local total = 0
	for _, pet in Rules.fridge(data) do
		total += Rules.petCps(pet)
	end
	return total
end

--[[
	アワっこを手持ちに加える。上限を超えたら一番弱い子を売ってコインにする。
	@param data プレイヤーデータ（書き換える）
	@param pet 加えるアワっこ
	@return 売れたコイン（売らなかったら0）
]]
function Rules.addPet(data: Data, pet: Pet): number
	table.insert(data.pets, pet)
	if #data.pets <= Config.MaxPets then
		return 0
	end
	local order = Rules.sortedPetIndexes(data)
	local weakest = order[#order]
	local price = Rules.petCps(data.pets[weakest]) * Config.SellSeconds
	table.remove(data.pets, weakest)
	data.coins += price
	return price
end

--[[
	戻ってきたときの「おかえりボーナス」。
	@param data プレイヤーデータ（lastSeen と冷蔵庫を使う）
	@param now 今の時刻（os.time()）
	@return もらえるコインと、計算に使った秒数
]]
function Rules.offlineBonus(data: Data, now: number): (number, number)
	if data.lastSeen <= 0 or now <= data.lastSeen then
		return 0, 0
	end
	local seconds = math.min(now - data.lastSeen, Config.OfflineMaxSeconds)
	return math.floor(Rules.coinsPerSecond(data) * seconds * Config.OfflineRate), seconds
end

-- 強化の種類
export type UpgradeKind = "power" | "bottle" | "flavor" | "boost" | "slot"

--[[
	次の強化の価格を調べる。
	@param data プレイヤーデータ
	@param kind 強化の種類
	@return 価格。これ以上強化できなければ nil
]]
function Rules.upgradeCost(data: Data, kind: string): number?
	if kind == "power" then
		return if data.powerLevel < Config.MaxPowerLevel then Config.powerCost(data.powerLevel) else nil
	elseif kind == "bottle" then
		local next = Config.Bottles[data.bottle + 1]
		return if next then next.cost else nil
	elseif kind == "flavor" then
		local next = Config.Flavors[data.flavor + 1]
		return if next then next.cost else nil
	elseif kind == "boost" then
		return Config.BoostCosts[data.boostLevel]
	elseif kind == "slot" then
		return if data.slots < Config.MaxSlots then Config.slotCost(data.slots) else nil
	end
	return nil
end

--[[
	強化を買う。コインが足りなければ何も変えない。
	@param data プレイヤーデータ（書き換える）
	@param kind 強化の種類
	@return 買えたら true、だめなら false と理由
]]
function Rules.buyUpgrade(data: Data, kind: string): (boolean, string?)
	local cost = Rules.upgradeCost(data, kind)
	if cost == nil then
		return false, "これ以上は強化できません"
	end
	if data.coins < cost then
		return false, "コインが足りません"
	end
	data.coins -= cost
	if kind == "power" then
		data.powerLevel += 1
	elseif kind == "bottle" then
		data.bottle += 1
	elseif kind == "flavor" then
		data.flavor += 1
	elseif kind == "boost" then
		data.boostLevel += 1
	elseif kind == "slot" then
		data.slots += 1
	end
	return true, nil
end

return Rules
